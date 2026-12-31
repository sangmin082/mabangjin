#!/usr/bin/env python3
"""앱 버전(과 인앱결제)을 심사에 제출한다. 무엇이 막는지 그대로 보고한다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""
import json
import sys

from asc_metadata import call, editable_version, summary


def enable_game_center(app_id, version_id):
    """1:1 대전이 Game Center를 쓰므로 버전에 Game Center를 켠다 (웹의 버전 페이지 'Game Center' 체크와 같다)."""
    found = call("GET", f"/v1/apps/{app_id}/gameCenterDetail", soft=True)
    detail = (found or {}).get("data")
    if not detail:
        made = call("POST", "/v1/gameCenterDetails", soft=True, body={"data": {
            "type": "gameCenterDetails",
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        detail = (made or {}).get("data")
        summary(f"- Game Center: 앱에 켬 {'완료' if detail else '**실패**'}")
    linked = call("GET", f"/v1/appStoreVersions/{version_id}/gameCenterAppVersion", soft=True)
    if (linked or {}).get("data"):
        summary("- Game Center: 이 버전에 이미 켜져 있음")
        return
    made = call("POST", "/v1/gameCenterAppVersions", soft=True, body={"data": {
        "type": "gameCenterAppVersions",
        "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}}}})
    version_gc = (made or {}).get("data")
    summary(f"- Game Center: 이 버전에 켬 {'완료' if version_gc else '**실패**'}")


def add_game_center_items(app_id, submission_id):
    """심사를 기다리는 순위표와 업적 버전을 같은 제출 건에 넣는다."""
    detail = ((call("GET", f"/v1/apps/{app_id}/gameCenterDetail", soft=True) or {}).get("data") or {}).get("id")
    if not detail:
        return
    for kind, label in (("gameCenterLeaderboards", "순위표"), ("gameCenterAchievements", "업적")):
        listed = call("GET", f"/v1/gameCenterDetails/{detail}/{kind}", {"limit": 200}, soft=True) or {}
        added = failed = 0
        for item in listed.get("data", []):
            versions = call("GET", f"/v2/{kind}/{item['id']}/versions", {"limit": 10}, soft=True) or {}
            for version in versions.get("data", []):
                if version["attributes"].get("state") != "PREPARE_FOR_SUBMISSION":
                    continue
                relation = "gameCenterLeaderboardVersion" if kind == "gameCenterLeaderboards" else "gameCenterAchievementVersion"
                ok = call("POST", "/v1/reviewSubmissionItems", soft=True, body={"data": {
                    "type": "reviewSubmissionItems",
                    "relationships": {
                        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": submission_id}},
                        relation: {"data": {"type": version["type"], "id": version["id"]}},
                    }}})
                if ok is None:
                    failed += 1
                else:
                    added += 1
        summary(f"- Game Center {label}: {added}개 제출 건에 넣음" + (f", **{failed}개 실패**" if failed else ""))


def main():
    meta = json.load(open("store/metadata.json"))
    apps = call("GET", "/v1/apps", {"filter[bundleId]": meta["bundle_id"]})["data"]
    if not apps:
        sys.exit(f"::error::{meta['bundle_id']} 앱이 없습니다")
    app_id = apps[0]["id"]
    version = editable_version(app_id, meta["version"])
    summary(f"## 심사 제출: {meta['version']} ({version['attributes']['appStoreState']})")

    # 인앱결제: 새 상품은 앱 버전과 함께 심사받는다
    for product in ([meta["iap"]] if meta.get("iap") else []) + meta.get("iaps", []):
        found = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2",
                     {"filter[productId]": product["product_id"], "limit": 1})["data"]
        if not found:
            summary(f"- 인앱결제 {product['product_id']}: **없음**")
            continue
        iap = found[0]
        state = iap["attributes"].get("state")
        if state == "READY_TO_SUBMIT":
            res = call("POST", "/v1/inAppPurchaseSubmissions", soft=True, body={"data": {
                "type": "inAppPurchaseSubmissions",
                "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap["id"]}}}}})
            summary(f"- 인앱결제 {product['product_id']} 제출: {'요청함' if res is not None else '**실패: 위 로그 확인**'}")
        else:
            summary(f"- 인앱결제 {product['product_id']} 상태: {state}")

    enable_game_center(app_id, version["id"])

    # 앱 버전: 열려 있는 제출 건이 있으면 그것을 쓰고, 없으면 새로 만든다
    opened = call("GET", "/v1/reviewSubmissions",
                  {"filter[app]": app_id, "filter[state]": "READY_FOR_REVIEW", "limit": 5})["data"]
    if opened:
        submission_id = opened[0]["id"]
    else:
        made = call("POST", "/v1/reviewSubmissions", soft=True, body={"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        if made is None:
            summary("- 앱 제출: **제출 건을 만들지 못함**")
            sys.exit(1)
        submission_id = made["data"]["id"]
    items = call("GET", f"/v1/reviewSubmissions/{submission_id}/items", {"limit": 50}, soft=True) or {"data": []}
    if not items["data"]:
        added = call("POST", "/v1/reviewSubmissionItems", soft=True, body={"data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": submission_id}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}},
            }}})
        if added is None:
            summary("- 앱 제출: **버전을 제출 건에 넣지 못함 — 위 로그의 이유를 확인** (대개 앱 개인정보 보호 미신고)")
            sys.exit(1)
    add_game_center_items(app_id, submission_id)
    done = call("PATCH", f"/v1/reviewSubmissions/{submission_id}", soft=True, body={"data": {
        "type": "reviewSubmissions", "id": submission_id, "attributes": {"submitted": True}}})
    if done is None:
        summary("- 앱 제출: **제출하지 못함 — 위 로그의 이유를 확인**")
        sys.exit(1)
    summary(f"- 앱 제출: 심사에 제출함 ({done['data']['attributes'].get('state')})")


if __name__ == "__main__":
    main()
