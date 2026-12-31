#!/usr/bin/env python3
"""store/gamecenter.json의 순위표와 업적을 App Store Connect에 만든다. 이미 있는 것은 건너뛴다.

업적 그림은 store/gamecenter/<art>.png (scripts/gc_images.py로 그린다).
만든 항목은 다음 버전 심사 때 함께 제출된다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, DRY_RUN(선택)
"""
import datetime
import json
import sys

from asc_metadata import call, summary, upload_asset

LOCALES = {"ko": "ko", "en": "en-US"}
# 번역 파일의 언어 → App Store Connect 언어
EXTRA_LOCALES = {"ja": ["ja"], "zh-Hant": ["zh-Hant"], "es": ["es-ES", "es-MX"], "de": ["de-DE"]}


def extra_translations():
    """scripts/translations/<언어>.json 의 gamecenter 부분 {ASC 언어: 표}"""
    tables = {}
    for name, locales in EXTRA_LOCALES.items():
        try:
            data = json.load(open(f"scripts/translations/{name}.json")).get("gamecenter", {})
        except FileNotFoundError:
            continue
        for locale in locales:
            tables[locale] = data
    return tables


def next_monday_utc():
    today = datetime.datetime.now(datetime.timezone.utc).date()
    monday = today + datetime.timedelta(days=(7 - today.weekday()) % 7 or 7)
    return f"{monday.isoformat()}T00:00:00.000Z"


def detail_id(app_id):
    found = call("GET", f"/v1/apps/{app_id}/gameCenterDetail", soft=True)
    detail = (found or {}).get("data")
    if not detail:
        sys.exit("::error::앱에 Game Center가 켜져 있지 않습니다")
    return detail["id"]


def existing(detail, kind):
    found = call("GET", f"/v1/gameCenterDetails/{detail}/{kind}", {"limit": 200}, soft=True) or {}
    return {x["attributes"]["vendorIdentifier"]: x["id"] for x in found.get("data", [])}


def localizations(kind, parent_id):
    found = call("GET", f"/v1/{kind}/{parent_id}/localizations", {"limit": 50}, soft=True) or {}
    return {x["attributes"]["locale"]: x for x in found.get("data", [])}


def leaderboards(detail, items):
    have = existing(detail, "gameCenterLeaderboards")
    for item in items:
        board = have.get(item["id"])
        if not board:
            made = call("POST", "/v1/gameCenterLeaderboards", soft=True, body={"data": {
                "type": "gameCenterLeaderboards",
                "attributes": {
                    "referenceName": item["ref"], "vendorIdentifier": item["id"],
                    "defaultFormatter": item.get("formatter", "INTEGER"), "submissionType": "BEST_SCORE",
                    "scoreSortType": item.get("sort", "DESC"),
                    # 매주 다시 시작하는 순위표
                    **({"recurrenceStartDate": next_monday_utc(),
                        "recurrenceDuration": f"P{item['recurring_days']}D",
                        "recurrenceRule": "FREQ=WEEKLY;INTERVAL=1"} if item.get("recurring_days") else {}),
                },
                "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail}}}}})
            board = ((made or {}).get("data") or {}).get("id")
            summary(f"- 순위표 {item['ref']}: {'만듦' if board else '**실패**'}")
            if not board:
                continue
        else:
            summary(f"- 순위표 {item['ref']}: 이미 있음")
        have_locs = localizations("gameCenterLeaderboards", board)
        wanted = {}
        for short, locale in LOCALES.items():
            wanted[locale] = {"name": item[short], "suffix": item[f"suffix_{short}"],
                              "suffix_one": item["suffix_one_en"] if short == "en" else ""}
        for locale, table in extra_translations().items():
            if item["id"] in table.get("leaderboards", {}):
                wanted[locale] = table["leaderboards"][item["id"]]
        for locale, values in wanted.items():
            if locale in have_locs:
                continue
            attrs = {"locale": locale, "name": values["name"]}
            if values.get("suffix"):
                attrs["formatterSuffix"] = values["suffix"]
            if values.get("suffix_one"):
                attrs["formatterSuffixSingular"] = values["suffix_one"]
            ok = call("POST", "/v1/gameCenterLeaderboardLocalizations", soft=True, body={"data": {
                "type": "gameCenterLeaderboardLocalizations", "attributes": attrs,
                "relationships": {"gameCenterLeaderboard": {"data": {"type": "gameCenterLeaderboards", "id": board}}}}})
            summary(f"  - {locale}: {'넣음' if ok else '**실패**'}")


def achievements(detail, items):
    have = existing(detail, "gameCenterAchievements")
    for item in items:
        ach = have.get(item["id"])
        if not ach:
            made = call("POST", "/v1/gameCenterAchievements", soft=True, body={"data": {
                "type": "gameCenterAchievements",
                "attributes": {
                    "referenceName": item["ref"], "vendorIdentifier": item["id"], "points": item["points"],
                    "showBeforeEarned": True, "repeatable": False,
                },
                "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail}}}}})
            ach = ((made or {}).get("data") or {}).get("id")
            summary(f"- 업적 {item['ref']}: {'만듦' if ach else '**실패**'}")
            if not ach:
                continue
        else:
            summary(f"- 업적 {item['ref']}: 이미 있음")
        have_locs = localizations("gameCenterAchievements", ach)
        wanted = {locale: item[short] for short, locale in LOCALES.items()}
        for locale, table in extra_translations().items():
            if item["id"] in table.get("achievements", {}):
                wanted[locale] = table["achievements"][item["id"]]
        for locale, texts in wanted.items():
            loc = have_locs.get(locale)
            if not loc:
                name, before, after = texts
                made = call("POST", "/v1/gameCenterAchievementLocalizations", soft=True, body={"data": {
                    "type": "gameCenterAchievementLocalizations",
                    "attributes": {"locale": locale, "name": name,
                                   "beforeEarnedDescription": before, "afterEarnedDescription": after},
                    "relationships": {"gameCenterAchievement": {"data": {"type": "gameCenterAchievements", "id": ach}}}}})
                loc = (made or {}).get("data")
                summary(f"  - {locale}: {'넣음' if loc else '**실패**'}")
                if not loc:
                    continue
            image = call("GET", f"/v1/gameCenterAchievementLocalizations/{loc['id']}/gameCenterAchievementImage", soft=True)
            current = (image or {}).get("data")
            if current:
                state = ((current["attributes"].get("assetDeliveryState") or {}).get("state")) or ""
                if state in ("COMPLETE", "UPLOAD_COMPLETE"):
                    continue
                # 올리다 만 그림은 지우고 다시 올린다
                call("DELETE", f"/v1/gameCenterAchievementImages/{current['id']}", soft=True)
            ok = upload_asset("gameCenterAchievementImages", "gameCenterAchievementLocalization",
                              "gameCenterAchievementLocalizations", loc["id"], f"store/gamecenter/{item['art']}.png",
                              checksum=False)
            summary(f"  - {locale} 그림: {'올림' if ok else '**실패**'}")


def review_states(detail):
    """심사에 낼 Game Center 항목(버전)의 상태를 보고한다. v2 API가 없으면 그렇다고 적는다."""
    summary("## 심사 상태")
    for kind, label in (("gameCenterLeaderboards", "순위표"), ("gameCenterAchievements", "업적")):
        for vendor, item_id in sorted(existing(detail, kind).items()):
            found = call("GET", f"/v2/{kind}/{item_id}/versions", {"limit": 10}, soft=True)
            if found is None:
                summary(f"- {label} {vendor}: 버전 정보 없음")
                continue
            states = ", ".join(f"{v['id'][:8]} {v['attributes'].get('state')}" for v in found.get("data", []))
            summary(f"- {label} {vendor}: {states or '버전 없음'}")


def main():
    meta = json.load(open("store/metadata.json"))
    data = json.load(open("store/gamecenter.json"))
    apps = call("GET", "/v1/apps", {"filter[bundleId]": meta["bundle_id"]})["data"]
    if not apps:
        sys.exit(f"::error::{meta['bundle_id']} 앱이 없습니다")
    detail = detail_id(apps[0]["id"])
    summary("## Game Center 순위표")
    leaderboards(detail, data["leaderboards"])
    summary("## Game Center 업적")
    achievements(detail, data["achievements"])
    review_states(detail)


if __name__ == "__main__":
    main()
