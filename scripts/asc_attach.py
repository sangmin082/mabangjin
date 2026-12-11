#!/usr/bin/env python3
"""파일 하나를 App Store Connect의 앱 심사 정보 › 첨부 파일에 올린다. 있던 첨부는 지우고 바꾼다.

    python3 scripts/asc_attach.py video/mabangjin-review.mp4

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""
import json
import sys

from asc_metadata import call, editable_version, summary, upload_asset


def main():
    path = sys.argv[1]
    meta = json.load(open("store/metadata.json"))
    apps = call("GET", "/v1/apps", {"filter[bundleId]": meta["bundle_id"]})["data"]
    if not apps:
        sys.exit(f"::error::{meta['bundle_id']} 앱이 없습니다")
    version = editable_version(apps[0]["id"], meta["version"])
    detail = call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail").get("data")
    if not detail:
        sys.exit("::error::심사 정보가 없습니다. App Store metadata 워크플로를 먼저 실행하세요")
    old = call("GET", f"/v1/appStoreReviewDetails/{detail['id']}/appStoreReviewAttachments", {"limit": 50})["data"]
    for item in old:
        call("DELETE", f"/v1/appStoreReviewAttachments/{item['id']}")
    ok = upload_asset("appStoreReviewAttachments", "appStoreReviewDetail", "appStoreReviewDetails", detail["id"], path)
    if not ok:
        sys.exit("::error::첨부 파일을 올리지 못했습니다")
    summary(f"심사 정보 첨부 파일: {path} 올림 (기존 {len(old)}개 지움)")
    print("첨부 완료")


if __name__ == "__main__":
    main()
