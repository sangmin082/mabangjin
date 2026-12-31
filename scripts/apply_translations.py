#!/usr/bin/env python3
"""scripts/translations/<언어>.json의 스토어 문구와 인앱결제 이름을 store/metadata.json에 넣는다.

    python3 scripts/apply_translations.py

앱 화면 문구는 scripts/strings.py가, Game Center 문구는 scripts/asc_gamecenter.py가 같은 파일에서 바로 읽는다.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
# 번역 파일 → App Store Connect 언어
LOCALES = {"ja": ["ja"], "zh-Hant": ["zh-Hant"], "es": ["es-ES", "es-MX"], "de": ["de-DE"]}
LIMITS = {"name": 30, "subtitle": 30, "keywords": 100, "promotionalText": 170, "description": 4000, "whatsNew": 4000}


def main():
    path = ROOT / "store" / "metadata.json"
    meta = json.loads(path.read_text())
    for name, locales in LOCALES.items():
        source = ROOT / "scripts" / "translations" / f"{name}.json"
        if not source.exists():
            print(f"{name}: 번역 파일 없음")
            continue
        data = json.loads(source.read_text())
        store = data["store"]
        for key, limit in LIMITS.items():
            if len(store[key]) > limit:
                raise SystemExit(f"{name} {key}: {len(store[key])}자 (최대 {limit})")
            if "·" in store[key]:
                raise SystemExit(f"{name} {key}: 가운데 점이 들어 있음")
        for locale in locales:
            meta["app_info"][locale] = {"name": store["name"], "subtitle": store["subtitle"]}
            meta["version_localizations"][locale] = {k: store[k] for k in
                                                     ("description", "keywords", "promotionalText", "whatsNew")}
            for product in [meta["iap"]] + meta.get("iaps", []):
                names = data.get("iap", {}).get(product["product_id"])
                if names:
                    product["localizations"][locale] = names
        print(f"{name}: {', '.join(locales)}")
    path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
