#!/usr/bin/env python3
"""App Store Connect API로 배포 준비를 자동화한다.

- 번들 ID가 없으면 등록한다.
- 앱 레코드가 있는지 확인한다(애플이 API로 앱 생성을 막아 두어 이것만은 웹에서 한 번 만들어야 한다).
- TestFlight에 올라간 가장 큰 빌드 번호 + 1을 다음 빌드 번호로 정한다.
- 내부 테스터 그룹을 만들고(모든 빌드 자동 접근) 계정 소유자를 테스터로 넣는다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"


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


def call(method, path, params=None, body=None):
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            return json.load(res)
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        sys.exit(f"::error::App Store Connect API {method} {path} 실패 ({e.code}): {detail}")


def ensure_bundle_id(identifier, name):
    found = call("GET", "/v1/bundleIds", {"filter[identifier]": identifier, "limit": 200})["data"]
    if any(b["attributes"]["identifier"] == identifier for b in found):
        print(f"번들 ID 있음: {identifier}")
        return
    ascii_name = "".join(ch for ch in name if ch.isascii() and (ch.isalnum() or ch == " ")).strip()
    call("POST", "/v1/bundleIds", body={"data": {"type": "bundleIds", "attributes": {
        "identifier": identifier,
        "name": ascii_name or identifier.split(".")[-1],
        "platform": "IOS",
    }}})
    print(f"번들 ID 등록함: {identifier}")


def ensure_capabilities(identifier, capabilities, entitlements):
    """번들 ID에 기능(예: GAME_CENTER)을 켜고, 배포 프로파일에 그 권한이 빠져 있으면 다시 만들라고 알린다."""
    bundle = next(b for b in call("GET", "/v1/bundleIds", {"filter[identifier]": identifier, "limit": 200})["data"]
                  if b["attributes"]["identifier"] == identifier)
    enabled = {c["attributes"]["capabilityType"]
               for c in call("GET", f"/v1/bundleIds/{bundle['id']}/bundleIdCapabilities")["data"]}
    for capability in capabilities:
        if capability in enabled:
            print(f"기능 켜져 있음: {capability}")
            continue
        call("POST", "/v1/bundleIdCapabilities", body={"data": {
            "type": "bundleIdCapabilities",
            "attributes": {"capabilityType": capability},
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle["id"]}}},
        }})
        print(f"기능 켬: {capability}")

    # match가 만든 배포 프로파일 안에 권한이 들어 있는지 본다. 없으면 프로파일을 새로 만들어야 한다.
    name = f"match AppStore {identifier}"
    profiles = [p for p in call("GET", "/v1/profiles", {"filter[name]": name, "limit": 20})["data"]
                if p["attributes"].get("profileState") == "ACTIVE"]
    if not profiles:
        return False
    content = base64.b64decode(profiles[0]["attributes"].get("profileContent") or "")
    missing = [e for e in entitlements if e.encode() not in content]
    if missing:
        print(f"배포 프로파일에 권한이 없음: {', '.join(missing)} → 다시 만듦")
    return bool(missing)


def ensure_game_center(app_id):
    """앱에 Game Center를 켠다 (1:1 대전 매칭에 필요). 이미 켜져 있으면 그대로 둔다."""
    status, body = try_call("GET", f"/v1/apps/{app_id}/gameCenterDetail")
    if status == 200 and (body or {}).get("data"):
        print("Game Center 켜져 있음")
        return
    status, body = try_call("POST", "/v1/gameCenterDetails", body={"data": {
        "type": "gameCenterDetails",
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    print("Game Center 켬" if status in (200, 201) else f"Game Center 켜기 실패 ({status}): {error_codes(body)}")


def find_app(identifier):
    apps = call("GET", "/v1/apps", {"filter[bundleId]": identifier})["data"]
    return next((a for a in apps if a["attributes"]["bundleId"] == identifier), None)


def next_build_number(app_id, minimum):
    builds = call("GET", "/v1/builds", {"filter[app]": app_id, "sort": "-version", "limit": 1})["data"]
    latest = max((int(b["attributes"]["version"]) for b in builds if b["attributes"]["version"].isdigit()), default=0)
    return max(latest + 1, minimum)


def try_call(method, path, params=None, body=None):
    """실패해도 멈추지 않는 호출. (상태 코드, 응답) — 저장소가 공개라 응답 내용은 로그에 찍지 않는다."""
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            raw = res.read()
            return res.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, {}


def error_codes(response):
    return ", ".join(err.get("code", "?") for err in response.get("errors", [])) or "알 수 없음"


TESTER_GROUP = "Internal"


def ensure_internal_tester(app_id):
    """내부 테스터 그룹에 계정 소유자를 넣는다. 실패해도 업로드는 계속한다. 이메일은 출력하지 않는다."""
    status, res = try_call("GET", f"/v1/apps/{app_id}/betaGroups", {"limit": 200})
    if status != 200:
        return f"테스터 그룹을 읽지 못함 ({status}: {error_codes(res)})"
    group = next((g for g in res["data"] if g["attributes"].get("isInternalGroup")), None)
    if group is None:
        status, res = try_call("POST", "/v1/betaGroups", body={"data": {
            "type": "betaGroups",
            "attributes": {"name": TESTER_GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
        }})
        if status != 201:
            return f"테스터 그룹을 만들지 못함 ({status}: {error_codes(res)})"
        group = res["data"]
        print("내부 테스터 그룹을 만듦")
    group_id = group["id"]

    status, res = try_call("GET", "/v1/users", {"limit": 200})
    if status != 200:
        return f"팀 사용자를 읽지 못함 ({status}: {error_codes(res)}) — API 키 권한을 확인하세요"
    owner = next((u for u in res["data"] if "ACCOUNT_HOLDER" in (u["attributes"].get("roles") or [])), None)
    if owner is None:
        return "계정 소유자를 찾지 못함"
    attrs = owner["attributes"]
    email = attrs.get("username") or attrs.get("email")

    status, res = try_call("GET", f"/v1/betaGroups/{group_id}/betaTesters", {"limit": 200})
    if status == 200 and any((t["attributes"].get("email") or "").lower() == (email or "").lower() for t in res["data"]):
        return "계정 소유자가 이미 내부 테스터입니다"

    status, res = try_call("POST", "/v1/betaTesters", body={"data": {
        "type": "betaTesters",
        "attributes": {"email": email, "firstName": attrs.get("firstName"), "lastName": attrs.get("lastName")},
        "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group_id}]}},
    }})
    if status == 201:
        return "계정 소유자를 내부 테스터로 추가함"
    # 이미 다른 앱의 테스터로 있으면 그 테스터를 그룹에 넣는다
    first_error = f"{status}: {error_codes(res)}"
    status, res = try_call("GET", "/v1/betaTesters", {"filter[email]": email, "limit": 10})
    if status == 200 and res["data"]:
        tester_id = res["data"][0]["id"]
        status, res = try_call("POST", f"/v1/betaGroups/{group_id}/relationships/betaTesters",
                               body={"data": [{"type": "betaTesters", "id": tester_id}]})
        if status in (200, 204):
            return "계정 소유자를 내부 테스터로 추가함"
        return f"테스터를 그룹에 넣지 못함 ({status}: {error_codes(res)})"
    return f"테스터를 만들지 못함 ({first_error})"


def summary(text):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text + "\n")
    print(text)


def output(name, value):
    path = os.environ.get("GITHUB_OUTPUT")
    if path:
        with open(path, "a") as f:
            f.write(f"{name}={value}\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--name", required=True)
    parser.add_argument("--min-build", type=int, default=1)
    parser.add_argument("--tester-only", action="store_true", help="테스터만 추가하고 끝낸다")
    args = parser.parse_args()

    ensure_bundle_id(args.bundle_id, args.name)
    if not args.tester_only:
        stale = ensure_capabilities(args.bundle_id, ["GAME_CENTER"], ["com.apple.developer.game-center"])
        output("match_force", "true" if stale else "false")

    app = find_app(args.bundle_id)
    if app is None:
        summary(
            "## App Store Connect에 앱을 한 번 만들어 주세요\n\n"
            "애플이 API로 앱 생성을 허용하지 않아 이 단계만 웹에서 해야 합니다(약 1분).\n\n"
            "1. https://appstoreconnect.apple.com/apps 에서 **+ → 신규 앱**\n"
            "2. 아래 값을 그대로 입력\n\n"
            f"| 항목 | 값 |\n|---|---|\n| 플랫폼 | iOS |\n| 이름 | {args.name} |\n"
            f"| 기본 언어 | 한국어 |\n| 번들 ID | {args.bundle_id} |\n| SKU | {args.bundle_id} |\n"
            "| 사용자 액세스 | 전체 액세스 |\n\n"
            "3. 이 워크플로를 다시 실행하세요."
        )
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다. 실행 요약(Summary)의 안내를 따라 주세요.")

    ensure_game_center(app["id"])
    summary("### 내부 테스터\n" + ensure_internal_tester(app["id"]))
    if args.tester_only:
        return

    build = next_build_number(app["id"], args.min_build)
    print(f"앱 ID {app['id']}, 다음 빌드 번호 {build}")
    output("app_id", app["id"])
    output("build_number", build)


if __name__ == "__main__":
    main()
