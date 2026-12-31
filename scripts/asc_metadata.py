#!/usr/bin/env python3
"""App Store Connect에 스토어 정보·심사 메모를 채우고 상태를 보고한다.

- store/metadata.json의 이름·부제·설명·키워드·프로모션 텍스트를 한국어·영어(미국)로 넣는다.
- 지원·마케팅·개인정보 처리방침 URL을 넣는다.
- 심사 메모를 바꾸고, 처리가 끝난 최신 빌드를 버전에 연결한다.
- 카테고리, 연령 등급(모두 '없음'), 콘텐츠 권한(서드파티 콘텐츠 없음)을 넣는다.
- store/screenshots/<언어>/*.png 가 있으면 iPhone 6.9" 스크린샷으로 올린다(있던 것은 바꾼다).
- store/metadata.json에 iap가 있으면 인앱결제 상품을 만들고 이름·가격·판매 국가·심사용 스크린샷을 넣는다.
- 가격·앱 개인정보 보호처럼 웹에서 할 일은 상태만 보고한다.
- 심사 제출은 하지 않는다 (웹에서 '심사를 위해 제출').

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, SUPPORT_URL, PRIVACY_URL, VIDEO_URL(선택), DRY_RUN(선택)
"""

import glob
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"
DRY_RUN = os.environ.get("DRY_RUN") == "true"
# 거절·준비 중 등 메타데이터를 고칠 수 있는 버전 상태
EDITABLE_STATES = {
    "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED",
    "INVALID_BINARY", "WAITING_FOR_REVIEW",
}


def token():
    with open(os.environ["ASC_KEY_PATH"]) as f:
        key = f.read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


def call(method, path, params=None, body=None, soft=False):
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    if method != "GET" and DRY_RUN:
        print(f"  (dry run) {method} {path}")
        return {"data": {}}
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            raw = res.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        if soft:
            codes = ""
            try:
                codes = "; ".join(f"{x.get('code')}: {x.get('detail')}" for x in json.loads(detail).get("errors", []))
                for x in json.loads(detail).get("errors", []):
                    for where, items in ((x.get("meta") or {}).get("associatedErrors") or {}).items():
                        for item in items:
                            print(f"    - {where.split('?')[0]}: {item.get('code')}: {item.get('detail')}")
            except ValueError:
                pass
            print(f"  (실패: {method} {path} {e.code} {codes[:400]})")
            return None
        sys.exit(f"::error::App Store Connect API {method} {path} 실패 ({e.code}): {detail}")


def summary(text=""):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text + "\n")
    print(text)


def patch(kind, id_, attributes):
    call("PATCH", f"/v1/{kind}/{id_}", body={"data": {"type": kind, "id": id_, "attributes": attributes}})


def create(kind, attributes, relationships):
    return call("POST", f"/v1/{kind}", body={"data": {"type": kind, "attributes": attributes, "relationships": relationships}})


def editable_version(app_id, version_string):
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions", {"filter[platform]": "IOS", "limit": 50})["data"]
    for v in versions:
        a = v["attributes"]
        if a["versionString"] == version_string and a["appStoreState"] in EDITABLE_STATES:
            return v
    states = ", ".join(f"{v['attributes']['versionString']}={v['attributes']['appStoreState']}" for v in versions)
    # 업데이트: 아직 고칠 수 있는 다른 버전이 없고 같은 번호가 쓰인 적도 없으면 새 버전을 만든다
    taken = any(v["attributes"]["versionString"] == version_string for v in versions)
    pending = any(v["attributes"]["appStoreState"] in EDITABLE_STATES for v in versions)
    if not taken and not pending and not DRY_RUN:
        print(f"  {version_string} 버전을 새로 만듭니다")
        return create("appStoreVersions", {"platform": "IOS", "versionString": version_string},
                      {"app": {"data": {"type": "apps", "id": app_id}}})["data"]
    sys.exit(f"::error::고칠 수 있는 {version_string} 버전이 없습니다 ({states})")


def editable_app_info(app_id):
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    # 출시된 적 없는 앱은 하나뿐이고, 출시 후에는 '준비 중'인 쪽을 고친다
    for info in infos:
        if info["attributes"].get("appStoreState") != "READY_FOR_SALE":
            return info
    return infos[0]


def upsert_localizations(kind, parent_relationship, parent_type, parent_id, list_path, values_by_locale):
    """언어별 항목을 고치거나 새로 만든다. 이름은 이미 정해진 언어에서는 건드리지 않는다
    (웹에서 정한 이름이 다를 수 있고, 이름은 다른 앱과 겹치면 거부된다)."""
    existing = {loc["attributes"]["locale"]: loc for loc in call("GET", list_path, {"limit": 50})["data"]}
    for locale, values in values_by_locale.items():
        if locale in existing:
            patch(kind, existing[locale]["id"], {k: v for k, v in values.items() if k != "name"})
            print(f"  {kind} {locale}: 수정")
        else:
            create(kind, {"locale": locale, **values},
                   {parent_relationship: {"data": {"type": parent_type, "id": parent_id}}})
            print(f"  {kind} {locale}: 새로 만듦")


AGE_RATING_NONE = [
    "alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
    "medicalOrTreatmentInformation", "profanityOrCrudeHumor", "sexualContentGraphicAndNudity",
    "sexualContentOrNudity", "horrorOrFearThemes", "matureOrSuggestiveThemes", "violenceCartoonOrFantasy",
    "violenceRealisticProlongedGraphicOrSadistic", "violenceRealistic",
]
AGE_RATING_FALSE = [
    "gambling", "healthOrWellnessTopics", "lootBox", "messagingAndChat", "parentalControls",
    "ageAssurance", "unrestrictedWebAccess", "userGeneratedContent",
    "socialMedia", "socialMediaAgeRestricted", "sharedLocation", "datingAndRelationships",
]


def set_categories(info_id, categories):
    """기본 카테고리와 하위 카테고리 둘 (게임일 때)"""
    relationships = {name: {"data": {"type": "appCategories", "id": id_}} for name, id_ in categories.items()}
    res = call("PATCH", f"/v1/appInfos/{info_id}", soft=True,
               body={"data": {"type": "appInfos", "id": info_id, "relationships": relationships}})
    return res is not None


def set_age_rating(info_id, advertising=False):
    """폭력·도박·웹 접속 등 모든 항목을 '없음'으로 → 4+. 광고가 있으면 '광고 있음'만 켠다."""
    declaration = (call("GET", f"/v1/appInfos/{info_id}/ageRatingDeclaration", soft=True) or {}).get("data")
    if not declaration:
        return False
    attributes = {k: "NONE" for k in AGE_RATING_NONE}
    attributes.update({k: False for k in AGE_RATING_FALSE})
    attributes["advertising"] = advertising
    res = call("PATCH", f"/v1/ageRatingDeclarations/{declaration['id']}", soft=True,
               body={"data": {"type": "ageRatingDeclarations", "id": declaration["id"], "attributes": attributes}})
    return res is not None


def upload_screenshots(localization_id, files, display_type="APP_IPHONE_67"):
    """한 언어의 스크린샷을 올린다. 같은 크기의 기존 스크린샷은 지우고 다시 올린다. 올린 장수를 돌려준다."""
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/appScreenshotSets",
                {"include": "appScreenshots", "limit": 50}, soft=True)
    if sets is None:
        return 0
    target = next((x for x in sets["data"] if x["attributes"]["screenshotDisplayType"] == display_type), None)
    if target is None:
        made = call("POST", "/v1/appScreenshotSets", soft=True, body={"data": {
            "type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": display_type},
            "relationships": {"appStoreVersionLocalization": {
                "data": {"type": "appStoreVersionLocalizations", "id": localization_id}}},
        }})
        if made is None:
            return 0
        set_id = made["data"].get("id")
    else:
        set_id = target["id"]
        for old in target.get("relationships", {}).get("appScreenshots", {}).get("data", []):
            call("DELETE", f"/v1/appScreenshots/{old['id']}", soft=True)
    if DRY_RUN:
        return len(files)

    done = 0
    for path in files:
        blob = open(path, "rb").read()
        reserved = call("POST", "/v1/appScreenshots", soft=True, body={"data": {
            "type": "appScreenshots",
            "attributes": {"fileName": os.path.basename(path), "fileSize": len(blob)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}},
        }})
        if reserved is None:
            continue
        shot = reserved["data"]
        ok = True
        for op in shot["attributes"]["uploadOperations"]:
            req = urllib.request.Request(op["url"], data=blob[op["offset"]:op["offset"] + op["length"]], method=op["method"])
            for header in op["requestHeaders"]:
                req.add_header(header["name"], header["value"])
            try:
                urllib.request.urlopen(req).read()
            except urllib.error.HTTPError as e:
                print(f"  (스크린샷 조각 업로드 실패 {e.code}: {os.path.basename(path)})")
                ok = False
                break
        if not ok:
            continue
        committed = call("PATCH", f"/v1/appScreenshots/{shot['id']}", soft=True, body={"data": {
            "type": "appScreenshots", "id": shot["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()},
        }})
        if committed is not None:
            done += 1
            print(f"  스크린샷 올림: {path}")
    return done


def upload_asset(kind, parent_relationship, parent_type, parent_id, path, checksum=True):
    """파일 하나를 예약 → 조각 업로드 → 확정 순서로 올린다."""
    blob = open(path, "rb").read()
    reserved = call("POST", f"/v1/{kind}", soft=True, body={"data": {
        "type": kind,
        "attributes": {"fileName": os.path.basename(path), "fileSize": len(blob)},
        "relationships": {parent_relationship: {"data": {"type": parent_type, "id": parent_id}}},
    }})
    if reserved is None:
        return False
    asset = reserved["data"]
    for op in asset["attributes"]["uploadOperations"]:
        req = urllib.request.Request(op["url"], data=blob[op["offset"]:op["offset"] + op["length"]], method=op["method"])
        for header in op["requestHeaders"]:
            req.add_header(header["name"], header["value"])
        try:
            urllib.request.urlopen(req).read()
        except urllib.error.HTTPError as e:
            print(f"  (조각 업로드 실패 {e.code}: {os.path.basename(path)})")
            return False
    return call("PATCH", f"/v1/{kind}/{asset['id']}", soft=True, body={"data": {
        "type": kind, "id": asset["id"],
        "attributes": {"uploaded": True, **({"sourceFileChecksum": hashlib.md5(blob).hexdigest()} if checksum else {})},
    }}) is not None


# 승인된 상품은 이름과 설명을 고칠 수 없다 (새 언어는 더할 수 있다)
LOCKED_IAP_STATES = {"APPROVED", "WAITING_FOR_REVIEW", "IN_REVIEW"}


def item_state(iap_id):
    now = call("GET", f"/v2/inAppPurchases/{iap_id}", soft=True)
    return (now or {}).get("data", {}).get("attributes", {}).get("state")


def set_in_app_purchase(app_id, iap, excluded=()):
    """인앱결제 상품(비소모성)을 만들고 이름·설명·가격·판매 국가·심사용 스크린샷을 넣는다.
    이미 있는 것은 고치고, 가격과 판매 국가는 정해져 있으면 건드리지 않는다. 항목별 상태를 돌려준다."""
    state = {}
    ref = {"data": {"type": "inAppPurchases", "id": None}}
    found = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2",
                 {"filter[productId]": iap["product_id"], "limit": 1}, soft=True)
    if found is None:
        return {"상품": "**실패: 유료 앱 계약(계약·세금·금융)을 확인**"}
    if found["data"]:
        item = found["data"][0]
        iap_id = item["id"]
        call("PATCH", f"/v2/inAppPurchases/{iap_id}", soft=True, body={"data": {
            "type": "inAppPurchases", "id": iap_id, "attributes": {"reviewNote": iap["review_note"]}}})
        state["상품"] = f"있음 ({item['attributes'].get('state')})"
    else:
        made = call("POST", "/v2/inAppPurchases", soft=True, body={"data": {
            "type": "inAppPurchases",
            "attributes": {"name": iap["reference_name"], "productId": iap["product_id"],
                           "inAppPurchaseType": iap.get("type", "NON_CONSUMABLE"), "reviewNote": iap["review_note"]},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
        }})
        if made is None:
            return {"상품": "**실패: 유료 앱 계약(계약·세금·금융)을 확인**"}
        if DRY_RUN:
            return {"상품": "(dry run) 새로 만들 예정"}
        iap_id = made["data"]["id"]
        state["상품"] = "새로 만듦"
    ref["data"]["id"] = iap_id

    # 이름·설명
    listed = call("GET", f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations", {"limit": 50}, soft=True) or {}
    existing = {x["attributes"]["locale"]: x for x in listed.get("data", [])}
    done = 0
    for locale, values in iap["localizations"].items():
        if locale in existing and item_state(iap_id) in LOCKED_IAP_STATES:
            continue
        if locale in existing:
            ok = call("PATCH", f"/v1/inAppPurchaseLocalizations/{existing[locale]['id']}", soft=True, body={"data": {
                "type": "inAppPurchaseLocalizations", "id": existing[locale]["id"], "attributes": values}})
        else:
            ok = call("POST", "/v1/inAppPurchaseLocalizations", soft=True, body={"data": {
                "type": "inAppPurchaseLocalizations", "attributes": {"locale": locale, **values},
                "relationships": {"inAppPurchaseV2": ref}}})
        done += ok is not None
    state["이름·설명"] = f"{done}/{len(iap['localizations'])}개 언어"

    # 가격: 기준 국가와 따로 정한 나라는 직접, 나머지는 기준 국가에서 자동 환산
    base = iap["base_territory"]
    wanted = {t: float(v) for t, v in iap["prices"].items()}
    current = {}
    manual = call("GET", f"/v1/inAppPurchasePriceSchedules/{iap_id}/manualPrices",
                  {"include": "inAppPurchasePricePoint,territory", "limit": 200}, soft=True) or {}
    cost = {x["id"]: float(x["attributes"].get("customerPrice") or -1)
            for x in manual.get("included", []) if x["type"] == "inAppPurchasePricePoints"}
    for price in manual.get("data", []):
        if price["attributes"].get("endDate"):
            continue
        rel = price["relationships"]
        current[rel["territory"]["data"]["id"]] = cost.get(rel["inAppPurchasePricePoint"]["data"]["id"])
    label = ", ".join(f"{t} {iap['prices'][t]}" for t in iap["prices"])
    if current == wanted:
        state["가격"] = f"이미 정해져 있음 ({label})"
    else:
        points = {}
        for territory, amount in wanted.items():
            path, page = f"/v2/inAppPurchases/{iap_id}/pricePoints", {"filter[territory]": territory, "limit": 200}
            while path and territory not in points:
                listed = call("GET", path, page, soft=True)
                if listed is None:
                    break
                hit = next((x for x in listed["data"]
                            if float(x["attributes"].get("customerPrice") or -1) == amount), None)
                if hit:
                    points[territory] = hit["id"]
                following = listed.get("links", {}).get("next")
                path, page = (following[len(API):], None) if following else (None, None)
        missing = [t for t in wanted if t not in points]
        if missing:
            state["가격"] = f"**실패: 가격 단계를 찾지 못함 ({', '.join(missing)})**"
        else:
            res = call("POST", "/v1/inAppPurchasePriceSchedules", soft=True, body={
                "data": {"type": "inAppPurchasePriceSchedules", "relationships": {
                    "inAppPurchase": ref,
                    "baseTerritory": {"data": {"type": "territories", "id": base}},
                    "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${" + t + "}"} for t in points]},
                }},
                "included": [{"type": "inAppPurchasePrices", "id": "${" + t + "}", "attributes": {"startDate": None},
                              "relationships": {
                                  "inAppPurchaseV2": ref,
                                  "inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": point}},
                              }} for t, point in points.items()],
            })
            state["가격"] = f"{label}로 정함 (나머지 나라는 자동 환산)" if res is not None else "**실패: 웹에서 입력**"

    # 판매 국가: 뺄 나라를 뺀 전체
    territories = call("GET", "/v1/territories", {"limit": 200}, soft=True) or {"data": []}
    ids = [t["id"] for t in territories["data"] if t["id"] not in excluded]
    availability = (call("GET", f"/v2/inAppPurchases/{iap_id}/inAppPurchaseAvailability", soft=True) or {}).get("data")
    now_ids = None
    if availability:
        listed = call("GET", f"/v1/inAppPurchaseAvailabilities/{availability['id']}/availableTerritories",
                      {"limit": 200}, soft=True)
        now_ids = {t["id"] for t in listed["data"]} if listed else None
    if now_ids is not None and now_ids == set(ids):
        state["판매 국가"] = f"이미 정해져 있음 ({len(ids)}개 국가)"
    elif ids:
        res = call("POST", "/v1/inAppPurchaseAvailabilities", soft=True, body={"data": {
            "type": "inAppPurchaseAvailabilities", "attributes": {"availableInNewTerritories": True},
            "relationships": {"inAppPurchase": ref,
                              "availableTerritories": {"data": [{"type": "territories", "id": t} for t in ids]}},
        }})
        state["판매 국가"] = f"{len(ids)}개 국가로 정함" if res is not None else "**실패: 웹에서 입력**"
    if excluded:
        state["판매 국가"] = state.get("판매 국가", "") + f" · 제외: {', '.join(sorted(excluded))}"

    # 심사용 스크린샷 (결제 버튼이 보이는 화면)
    shot = iap.get("review_screenshot")
    if shot and os.path.exists(shot):
        if (call("GET", f"/v2/inAppPurchases/{iap_id}/appStoreReviewScreenshot", soft=True) or {}).get("data"):
            state["심사용 스크린샷"] = "이미 있음"
        else:
            ok = upload_asset("inAppPurchaseAppStoreReviewScreenshots", "inAppPurchaseV2", "inAppPurchases", iap_id, shot)
            state["심사용 스크린샷"] = "올림" if ok else "**실패: 웹에서 올리기**"
    else:
        state["심사용 스크린샷"] = "**파일 없음**"

    now = call("GET", f"/v2/inAppPurchases/{iap_id}", soft=True)
    if now:
        state["상태"] = now["data"]["attributes"].get("state")
    return state


def set_free_price(app_id, base_territory="KOR"):
    """가격표가 없으면 무료로 정한다. 이미 정해져 있으면 건드리지 않는다."""
    existing = call("GET", f"/v1/appPriceSchedules/{app_id}/manualPrices", {"limit": 1}, soft=True)
    if existing and existing.get("data"):
        return "이미 정해져 있음"
    points = call("GET", f"/v1/apps/{app_id}/appPricePoints",
                  {"filter[territory]": base_territory, "limit": 200}, soft=True)
    if points is None:
        return None
    free = next((x for x in points["data"] if float(x["attributes"].get("customerPrice") or 1) == 0), None)
    if free is None:
        print("  (무료 가격 단계를 찾지 못함)")
        return None
    res = call("POST", "/v1/appPriceSchedules", soft=True, body={
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": app_id}},
            "baseTerritory": {"data": {"type": "territories", "id": base_territory}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${price}"}]},
        }},
        "included": [{"type": "appPrices", "id": "${price}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}],
    })
    return "무료로 정함" if res is not None else None


def set_all_territories(app_id, excluded=()):
    """판매 국가가 정해져 있지 않으면 전체 국가로 정한다(뺄 나라는 빼고). 정해져 있으면 뺄 나라만 끈다."""
    note = f" · 제외: {', '.join(sorted(excluded))}" if excluded else ""
    if call("GET", f"/v1/apps/{app_id}/appAvailabilityV2", soft=True):
        turned_off, path, page = [], f"/v2/appAvailabilities/{app_id}/territoryAvailabilities", {"include": "territory", "limit": 200}
        while path:
            listed = call("GET", path, page, soft=True)
            if listed is None:
                return None
            for item in listed["data"]:
                territory = item["relationships"]["territory"]["data"]["id"]
                if territory in excluded and item["attributes"].get("available"):
                    ok = call("PATCH", f"/v1/territoryAvailabilities/{item['id']}", soft=True, body={"data": {
                        "type": "territoryAvailabilities", "id": item["id"], "attributes": {"available": False}}})
                    if ok is None:
                        return None
                    turned_off.append(territory)
            following = listed.get("links", {}).get("next")
            path, page = (following[len(API):], None) if following else (None, None)
        return ("이미 정해져 있음" + (f", 방금 뺌: {', '.join(turned_off)}" if turned_off else "")) + note
    territories = call("GET", "/v1/territories", {"limit": 200}, soft=True)
    if territories is None:
        return None
    ids = [t["id"] for t in territories["data"]]
    res = call("POST", "/v2/appAvailabilities", soft=True, body={
        "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {
            "app": {"data": {"type": "apps", "id": app_id}},
            "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": "${" + t + "}"} for t in ids]},
        }},
        "included": [{"type": "territoryAvailabilities", "id": "${" + t + "}", "attributes": {"available": t not in excluded},
                      "relationships": {"territory": {"data": {"type": "territories", "id": t}}}} for t in ids],
    })
    return f"{len(ids) - len(set(ids) & set(excluded))}개 국가로 정함{note}" if res is not None else None


def borrowed_contact(own_app_id, keys):
    """같은 계정의 다른 앱 심사 정보에서 연락처를 찾는다."""
    for other in (call("GET", "/v1/apps", {"limit": 200}, soft=True) or {}).get("data", []):
        if other["id"] == own_app_id:
            continue
        versions = call("GET", f"/v1/apps/{other['id']}/appStoreVersions", {"limit": 5}, soft=True) or {}
        for v in versions.get("data", []):
            found = (call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail", soft=True) or {}).get("data")
            if found and all(found["attributes"].get(k) for k in keys):
                print("  심사 연락처: 다른 앱에서 가져옴")
                return {k: found["attributes"][k] for k in keys}
    return None


def borrowed_copyright(own_app_id):
    """같은 계정의 다른 앱 버전에 적힌 저작권 표기를 찾는다 (이름은 저장소에 적지 않는다)."""
    for other in (call("GET", "/v1/apps", {"limit": 200}, soft=True) or {}).get("data", []):
        if other["id"] == own_app_id:
            continue
        versions = call("GET", f"/v1/apps/{other['id']}/appStoreVersions", {"limit": 5}, soft=True) or {}
        for v in versions.get("data", []):
            text = (v["attributes"].get("copyright") or "").strip()
            if text:
                return text
    return None


def main():
    meta = json.load(open("store/metadata.json"))
    support_url = os.environ["SUPPORT_URL"]
    privacy_url = os.environ["PRIVACY_URL"]
    video_url = os.environ.get("VIDEO_URL", "").strip()

    apps = call("GET", "/v1/apps", {"filter[bundleId]": meta["bundle_id"]})["data"]
    if not apps:
        sys.exit(f"::error::{meta['bundle_id']} 앱이 없습니다")
    app = apps[0]
    app_id = app["id"]
    version = editable_version(app_id, meta["version"])
    version_id = version["id"]
    summary(f"## {app['attributes']['name']} {meta['version']} ({version['attributes']['appStoreState']})")
    if DRY_RUN:
        summary("(dry run: 읽기만 하고 바꾸지 않음)")

    # 1) 앱 정보: 이름·부제·개인정보 처리방침 URL
    info = editable_app_info(app_id)
    upsert_localizations(
        "appInfoLocalizations", "appInfo", "appInfos", info["id"], f"/v1/appInfos/{info['id']}/appInfoLocalizations",
        {loc: {**values, "privacyPolicyUrl": privacy_url} for loc, values in meta["app_info"].items()},
    )

    # 2) 버전 정보: 설명·키워드·프로모션 텍스트·URL
    upsert_localizations(
        "appStoreVersionLocalizations", "appStoreVersion", "appStoreVersions", version_id,
        f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations",
        {loc: {**values, "supportUrl": support_url, "marketingUrl": support_url}
         for loc, values in meta["version_localizations"].items()},
    )

    # 저작권 표기: 비어 있으면 다른 앱의 표기에서 이름을 가져와 올해로 넣는다 (로그에 찍지 않음)
    copyright_ok = bool((version["attributes"].get("copyright") or "").strip())
    if not copyright_ok:
        text = borrowed_copyright(app_id)
        if text:
            holder = text.lstrip("©(cC) ").lstrip("0123456789-–, ").strip() or text
            copyright_ok = call("PATCH", f"/v1/appStoreVersions/{version_id}", soft=True, body={"data": {
                "type": "appStoreVersions", "id": version_id,
                "attributes": {"copyright": f"{time.strftime('%Y')} {holder}"}}}) is not None

    # 3) 심사 메모
    video = (f"is available here: {video_url}" if video_url
             else "is attached to this submission (App Review Information > Attachment).")
    notes = meta["review_notes"].replace("{VIDEO}", video)
    if len(notes) > 4000:
        sys.exit(f"::error::심사 메모가 4000자를 넘습니다 ({len(notes)})")
    contact_keys = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    detail = call("GET", f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail").get("data")
    contact = {k: detail["attributes"].get(k) for k in contact_keys} if detail else {}
    if not all(contact.get(k) for k in contact_keys):
        # 연락처는 저장소에 적지 않는다. 같은 계정의 다른 앱에 넣어 둔 것을 가져온다 (로그에 찍지 않음)
        contact = borrowed_contact(app_id, contact_keys) or {}
    has_contact = all(contact.get(k) for k in contact_keys)
    attributes = {"notes": notes, "demoAccountRequired": False, **({k: contact[k] for k in contact_keys} if has_contact else {})}
    if detail:
        ok = call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", soft=True, body={"data": {
            "type": "appStoreReviewDetails", "id": detail["id"], "attributes": attributes}}) is not None
        print("  심사 메모: 수정" if ok else "  심사 메모: 수정 실패 (연락처를 웹에서 넣은 뒤 다시 실행)")
    else:
        create("appStoreReviewDetails", attributes,
               {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}})
        print("  심사 메모: 새로 만듦")

    # 4) 빌드: 처리가 끝난 가장 최근 빌드
    builds = call("GET", "/v1/builds", {
        "filter[app]": app_id, "filter[processingState]": "VALID",
        "filter[preReleaseVersion.version]": meta["version"], "sort": "-uploadedDate", "limit": 1,
    })["data"]
    if builds:
        build = builds[0]
        call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build",
             body={"data": {"type": "builds", "id": build["id"]}})
        build_number = build["attributes"]["version"]
    else:
        build_number = None

    # 5) 카테고리·연령 등급·콘텐츠 권한
    categories_ok = set_categories(info["id"], meta["categories"]) if meta.get("categories") else None
    excluded = set(meta.get("excluded_territories", []))
    age_ok = set_age_rating(info["id"], advertising=bool(meta.get("ads")))
    iap_state = set_in_app_purchase(app_id, meta["iap"], excluded) if meta.get("iap") else {}
    for extra in meta.get("iaps", []):
        for key, value in set_in_app_purchase(app_id, extra, excluded).items():
            summary(f"- {extra['reference_name']} {key}: {value}")
    rights_ok = call("PATCH", f"/v1/apps/{app_id}", soft=True, body={"data": {
        "type": "apps", "id": app_id,
        "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}}) is not None

    price_state = territories_state = None
    if meta.get("price") == "free":
        price_state = set_free_price(app_id) or "**실패: 웹에서 입력**"
        territories_state = set_all_territories(app_id, excluded) or "**실패: 웹에서 입력**"

    # 6) 스크린샷: store/screenshots/<언어>/*.png
    uploaded = {}
    for loc in call("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations", {"limit": 50})["data"]:
        files = sorted(glob.glob(f"store/screenshots/{loc['attributes']['locale']}/*.png"))[:10]
        if files:
            uploaded[loc["attributes"]["locale"]] = (upload_screenshots(loc["id"], files), len(files))

    # 7) 웹에서 할 일 점검
    summary("\n| 항목 | 상태 |\n|---|---|")
    summary(f"| 이름·부제·설명·키워드·프로모션 (한국어, 영어) | 입력함 |")
    summary(f"| 지원·마케팅 URL | {support_url} |")
    summary(f"| 개인정보 처리방침 URL | {privacy_url} |")
    summary(f"| 심사 메모 | 입력함 ({len(notes)}자){' · 영상 링크 포함' if video_url else ' · 영상은 심사 정보 첨부 파일로'} |")
    summary(f"| 심사 연락처 | {'있음' if has_contact else '**없음: 웹에서 이름·전화·이메일 입력**'} |")
    summary(f"| 빌드 | {build_number or '**처리된 빌드 없음**'} |")
    summary(f"| 저작권 표기 | {'있음' if copyright_ok else '**없음: 웹의 버전 페이지 › 저작권에 입력**'} |")
    mark = lambda ok: "입력함" if ok else "**실패: 웹에서 입력**"
    if categories_ok is not None:
        summary(f"| 카테고리 | {mark(categories_ok)} |")
    summary(f"| 연령 등급 ({'광고 있음, 나머지 없음' if meta.get('ads') else '모두 없음'}) | {mark(age_ok)} |")
    for key, value in iap_state.items():
        summary(f"| 인앱결제 {key} | {value} |")
    summary(f"| 콘텐츠 권한 (서드파티 없음) | {mark(rights_ok)} |")
    if price_state:
        summary(f"| 가격 무료 | {price_state} |")
        summary(f"| 판매 국가 | {territories_state} |")
    for locale, (done, total) in uploaded.items():
        summary(f"| 스크린샷 올리기 {locale} | {done}/{total}장 |")

    locs = call("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations", {"limit": 50})["data"]
    for loc in locs:
        sets = call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets",
                    {"include": "appScreenshots", "limit": 50}, soft=True) or {}
        counts = {}
        for s in sets.get("data", []):
            n = len(s.get("relationships", {}).get("appScreenshots", {}).get("data", []))
            counts[s["attributes"]["screenshotDisplayType"]] = n
        has_phone = any(k.startswith("APP_IPHONE_6") and n > 0 for k, n in counts.items())
        state = ", ".join(f"{k} {n}장" for k, n in counts.items()) or "없음"
        summary(f"| 스크린샷 {loc['attributes']['locale']} | {state}{'' if has_phone else ' — **iPhone 6.9″ 스크린샷 필요**'} |")

    price = call("GET", f"/v1/appPriceSchedules/{app_id}/manualPrices",
                 {"include": "appPricePoint", "limit": 5}, soft=True) or {}
    points = {p["id"]: p for p in price.get("included", []) if p["type"] == "appPricePoints"}
    prices = [points[m["relationships"]["appPricePoint"]["data"]["id"]]["attributes"].get("customerPrice")
              for m in price.get("data", []) if m["relationships"]["appPricePoint"]["data"]["id"] in points]
    summary(f"| 가격 (기준 국가) | {', '.join(prices) or '**설정 안 됨**'} |")

    if iap_state:
        summary("\n인앱결제는 첫 심사 때 앱 버전과 함께 내야 한다: 웹의 버전 페이지 › '앱 내 구입 및 구독'에서 상품을 선택.")
    attachments = call("GET", f"/v1/appStoreReviewDetails/{detail['id']}/appStoreReviewAttachments",
                       {"limit": 50}, soft=True) if detail else None
    names = [a["attributes"].get("fileName") for a in (attachments or {}).get("data", [])]
    summary(f"| 심사 첨부 파일 | {', '.join(names) or '**없음: Review video 워크플로 실행**'} |")

    summary("\n남은 일: 웹에서 앱 개인정보 보호 신고 → '심사를 위해 제출'")


if __name__ == "__main__":
    main()
