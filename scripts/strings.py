#!/usr/bin/env python3
"""화면 문구의 영어 번역표. 실행하면 Mabangjin/Localizable.xcstrings와 InfoPlist.xcstrings를 다시 쓴다.

    python3 scripts/strings.py          # 다시 쓰기
    python3 scripts/strings.py --check  # 코드에 있는데 표에 없는 문구 찾기
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "Mabangjin"

STRINGS = {
    # 1.3: 주간 챌린지, 결과 공유, 힌트 묶음, 시간 연장
    "주간 챌린지": "Weekly Challenge",
    "주간 챌린지 완료": "Weekly Challenge Complete",
    "모두 같은 퍼즐 다섯 판, 합계 시간으로 순위": "The same five puzzles for everyone, ranked by total time",
    "이번 주 완료, 합계 %@": "Done this week, total %@",
    "%lld/%lld 완료": "%lld/%lld done",
    "%lld일 남음": "%lld days left",
    "이어 풀기": "Continue",
    "다섯 판 합계 %@": "Five-puzzle total %@",
    "결과 공유": "Share Result",
    "걸린 시간": "Time",
    "합계 시간": "Total time",
    "마방진 오늘의 퍼즐 #%lld: %@": "Mabangjin Daily Puzzle #%lld: %@",
    "마방진 주간 챌린지 다섯 판: %@": "Mabangjin Weekly Challenge, five puzzles: %@",
    "힌트를 다 썼습니다": "You're out of hints",
    "광고를 보면 힌트 %lld개, 힌트 묶음을 사면 %lld개를 받습니다": "Watch an ad for %lld hints, or buy a hint pack for %lld",
    "힌트 %lld개 구매": "Buy %lld Hints",
    "힌트 묶음": "Hint Pack",
    "힌트 %lld개를 바로 받습니다. 지금 %lld개 남음": "Get %lld hints right away. You have %lld left",
    "광고 보고 %lld초 더": "Watch an ad for %lld more seconds",
    "%lld초 더 하기": "%lld more seconds",
    "%lld단계 도전": "Play Stage %lld",
    "Game Center 로그인": "Sign In to Game Center",
    "Game Center에 로그인할 수 없습니다. 설정 앱의 Game Center에서 로그인한 뒤 다시 시도해 주세요": "Can't sign in to Game Center. Sign in under Settings > Game Center, then try again",
    "같은 퍼즐을 먼저 완성하는 사람이 이깁니다": "Whoever finishes the same puzzle first wins",
    # 1.2: 대전 등급, Game Center, 알림, 별점
    "나": "You",
    "빠른 매칭": "Quick Match",
    "친구 초대": "Invite a Friend",
    "찾는 중": "Searching",
    "먼저 완성하면 승리": "First to finish wins",
    "진행 공개": "Live progress",
    "청동 등급": "Bronze Rank",
    "은 등급": "Silver Rank",
    "금 등급": "Gold Rank",
    "수정 등급": "Crystal Rank",
    "다음 등급까지 %lld승": "%lld more wins to the next rank",
    "가장 높은 등급입니다": "You're at the top rank",
    "승률": "Win rate",
    "최고 연승": "Best streak",
    "순위표": "Leaderboards",
    "대전 승수, 별, 단계 순위": "Rankings for wins, stars and stages",
    "순위표와 업적": "Leaderboards & Achievements",
    "Game Center에서 별, 단계, 대전 순위 보기": "See your star, stage and match rankings in Game Center",
    "별점 남기기": "Rate the App",
    "마방진이 마음에 드셨다면 App Store에서 응원해 주세요": "If you enjoy Mabangjin, a rating on the App Store helps a lot",
    "알림": "Notifications",
    "하트가 다 찼을 때, 오늘의 퍼즐이 열렸을 때": "When your hearts are full and when a new daily puzzle opens",
    "하트가 가득 찼어요": "Your hearts are full",
    "%lld단계가 기다리고 있어요": "Stage %lld is waiting for you",
    "연속 %lld일 기록을 이어 가세요": "Keep your %lld-day streak going",
    "새로운 6×6 퍼즐이 열렸어요": "A new 6×6 puzzle is ready",
    "지도의 다음 길이 열려 있어요. %lld단계에 도전해 보세요": "The next path on the map is open. Try stage %lld",
    "상대": "Opponent",
    "상대를 기다리는 중…": "Waiting for an opponent…",
    "승": "Wins",
    "패": "Losses",
    "%lld단계": "Stage %lld",
    "%lld단계 완료": "Stage %lld clear",
    "1:1 대전": "1:1 Match",
    "광고 보고 하트 1개 받기": "Watch an ad for 1 heart",
    "광고 제거 (하트 무제한)": "Remove Ads (unlimited hearts)",
    "다음 단계": "Next Stage",
    "상대가 나갔습니다": "Your opponent left",
    "상대가 먼저 완성했습니다": "Your opponent finished first",
    "스테이지": "Stages",
    "승리": "You Win",
    "지금 나가면 이번 대전은 패배로 기록됩니다": "If you leave now, this match counts as a loss",
    "지도로": "Map",
    "패배": "You Lose",
    "하트 %lld개 남음": "%lld hearts left",
    "하트 무제한": "Unlimited hearts",
    "하트 받기": "Get a Heart",
    "하트가 없습니다": "Out of hearts",
    "하트는 30분마다 하나씩 다시 찹니다": "One heart refills every 30 minutes",
    "합이 맞지 않습니다": "The sums don't match",
    # 탭과 지도
    "퍼즐": "Puzzles",
    "대전": "Match",
    "더보기": "More",
    "시작": "Start",
    "기록": "Records",
    "단계": "Stages",
    "별": "Stars",
    "연속": "Day streak",
    "지역 %lld/%lld, 별 %lld개": "Region %lld/%lld, %lld stars",
    "미지의 땅": "Uncharted Land",
    "정상": "Summit",
    "끝에 무엇이 있을까요": "What waits at the top?",
    "출발": "Start",
    "이 너머는 아직 지도에 없습니다": "Beyond here is still off the map",
    "초원": "Meadow",
    "숲": "Forest",
    "호숫가": "Lakeside",
    "사막": "Desert",
    "붉은 협곡": "Red Canyon",
    "안개 늪": "Misty Marsh",
    "설원": "Snowfield",
    "화산": "Volcano",
    "구름 섬": "Cloud Isle",
    "고대 유적": "Ancient Ruins",
    "수정 동굴": "Crystal Cave",
    "별빛 하늘": "Starlit Sky",
    "마방진의 탑": "Tower of Squares",
    # 홈
    "마방진": "Magic Square",
    "가로, 세로, 대각선의 합을 모두 같게": "Make every row, column and diagonal add up the same",
    "오늘의 퍼즐": "Daily Puzzle",
    "오늘 완료, %lld일 연속": "Done today, %lld-day streak",
    "6×6 보통, %lld일 연속": "6×6 Normal, %lld-day streak",
    "6×6 보통, 매일 새 퍼즐": "6×6 Normal, new every day",
    "퍼즐 풀기": "Puzzles",
    "답이 하나뿐인 퍼즐": "One answer each",
    "쉬움": "Easy",
    "보통": "Normal",
    "어려움": "Hard",
    "%lld개 풀이": "%lld solved",
    "%lld개 풀이, 최고 기록 %@": "%lld solved, best %@",
    "자유 작성": "Free Build",
    "1만 놓인 %lld×%lld 빈 판": "Empty %lld×%lld board, only the 1 placed",
    "최종 시험": "The Trial",
    "7×7 한 시간 제한, 1만 놓인 빈 판": "7×7 in one hour, only the 1 placed",
    "7×7 한 시간 제한, %lld번 통과": "7×7 in one hour, passed %lld times",
    "규칙과 작성법": "Rules & Methods",
    "놓는 법, 합계 읽는 법": "Placing tiles, reading sums",
    # 광고 제거
    "광고 제거": "Remove Ads",
    "한 번 구매하면 배너와 전면 광고가 사라지고 힌트를 광고 없이 씁니다":
        "Buy once to remove banner and full-screen ads and use hints without watching ads",
    "구매 복원": "Restore Purchase",
    "개인정보 설정": "Privacy Settings",
    "결제를 마치지 못했습니다": "The purchase didn't go through",
    "잠시 뒤에 다시 시도해 주세요": "Please try again in a moment",
    "복원할 구매가 없습니다": "No purchase to restore",
    "확인": "OK",
    # 게임 화면
    "나가기": "Leave",
    "규칙": "Rules",
    "한 줄의 합 %lld": "Each line sums to %lld",
    "퍼즐을 만드는 중…": "Making a puzzle…",
    "놓을 칸을 누르세요": "Tap a cell to place it",
    "놓을 타일을 누르세요": "Tap a tile to place here",
    "옮길 칸을 누르세요. 한 번 더 누르면 타일이 빠집니다": "Tap a cell to move it. Tap again to take the tile back",
    "모든 줄의 합이 같아지도록 타일을 놓으세요": "Place the tiles so every line has the same sum",
    "타일을 고르고 칸을 누르세요. 가장자리 숫자는 그 줄에 남은 합입니다":
        "Pick a tile, then tap a cell. Edge numbers show what each line still needs",
    "틀린 자리에 있던 타일 %lld개를 돌려놓았습니다": "Returned %lld misplaced tiles",
    "한 칸을 채웠습니다": "Filled one cell",
    "다 채웠지만 합이 맞지 않는 줄이 있습니다": "The board is full, but some lines don't add up",
    "되돌리기": "Undo",
    "다시 하기": "Redo",
    "힌트": "Hint",
    "힌트 %lld": "Hint %lld",
    "힌트 +%lld": "Hint +%lld",
    "광고 보기": "Watch ad",
    "모두 치우기": "Clear all",
    "놓은 타일을 모두 치울까요?": "Take back every tile you placed?",
    "취소": "Cancel",
    "마방진 완성": "Magic square complete",
    "시험 통과": "Trial passed",
    "시간 초과": "Time's up",
    "걸린 시간 %@": "Time %@",
    "한 시간이 모두 흘렀습니다. 판은 사라집니다": "The hour has run out. The board is gone",
    "힌트 %lld번": "%lld hints",
    "다음 퍼즐": "Next puzzle",
    "새 판": "New board",
    "다시 도전": "Try again",
    "홈으로": "Home",
    # 규칙
    "닫기": "Close",
    "1부터 칸 수만큼의 수를 한 번씩 써서 가로줄, 세로줄, 두 대각선의 합을 모두 같게 만듭니다.":
        "Use each number from 1 up to the number of cells once, so that every row, every column and both diagonals add up to the same sum.",
    "타일 놓기": "Placing tiles",
    "타일을 누르고 칸을 누르면 놓입니다. 칸을 먼저 눌러도 됩니다. 놓인 타일은 눌러서 다른 칸으로 옮기고, 한 번 더 누르면 빠집니다.":
        "Tap a tile, then a cell. Cell first works too. Tap a placed tile to move it to another cell; tap it again to take it back.",
    "합계 읽기": "Reading the sums",
    "판 오른쪽과 아래의 숫자는 그 줄이 목표까지 얼마나 남았는지입니다. 오른쪽 위와 아래 모서리는 두 대각선입니다. 줄이 맞으면 표시가 초록으로 바뀝니다.":
        "The numbers right of and below the board show how much each line still needs. The two right-hand corners are the diagonals. A finished line turns green.",
    "답이 하나뿐인 퍼즐입니다. 쉬움은 한 칸 남은 줄을 빼기만 해도 풀리고, 어려워질수록 남은 수를 따져 봐야 합니다.":
        "Each puzzle has exactly one answer. Easy ones fall to subtracting along lines with one gap; harder ones make you reason about which numbers are left.",
    "1만 놓인 빈 판입니다. 합만 맞으면 어떤 배치든 정답입니다.":
        "An empty board with only the 1 placed. Any arrangement whose sums work is correct.",
    "7×7 자유 작성을 한 시간 안에 끝내야 합니다. 들어가는 순간 시간이 흐르고, 나가도 멈추지 않습니다. 합계는 맞았는지만 알려 줍니다.":
        "A 7×7 free build to finish within one hour. The clock starts the moment you enter and doesn't stop if you leave. Lines only tell you right or wrong.",
    "한 줄의 합": "Line sums",
    "작성법": "Methods",
    "홀수 판 (3×3, 5×5, 7×7)": "Odd boards (3×3, 5×5, 7×7)",
    "1을 맨 윗줄 가운데에 놓고, 오른쪽 위 칸으로 올라가며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 바로 아래 칸에 놓습니다.":
        "Put 1 in the middle of the top row, then keep stepping up and to the right for the next number. Wrap around when you leave the board; if the cell is taken, go one cell down instead.",
    "1이 다른 칸에 있을 때 (5×5, 7×7)": "When the 1 is elsewhere (5×5, 7×7)",
    "1에서 시작해 오른쪽으로 두 칸, 아래로 한 칸씩 건너뛰며 다음 수를 놓습니다. 판을 벗어나면 반대편으로 넘어가고, 갈 칸에 이미 수가 있으면 왼쪽으로 한 칸 옮깁니다. 1이 어디에 있든 통합니다.":
        "From the 1, jump two cells right and one down for each next number. Wrap around when you leave the board; if the cell is taken, move one cell left instead. It works wherever the 1 is.",
}


# 문구에 끼워 넣는 변수 중 문자열인 것
STRING_VARIABLES = {"clock(model.elapsed)", "clock(best)", "clock(total)", "clock(seconds)", "price"}


# Info.plist 키의 한국어 값 (나머지 문구는 한국어가 곧 키)
INFO_KO = {
    "CFBundleDisplayName": "마방진",
    "NSUserTrackingUsageDescription": "허용하면 관심사에 더 맞는 광고가 표시됩니다. 허용하지 않아도 앱은 똑같이 쓸 수 있습니다.",
}
INFO_EN = {
    "CFBundleDisplayName": "Magic Square",
    "NSUserTrackingUsageDescription": "Allowing this shows ads that are more relevant to you. The app works the same either way.",
}


# 그 밖의 언어: scripts/translations/<언어>.json (앱 코드의 언어 이름 → 파일 이름)
LANGUAGES = {"ja": "ja", "zh-Hant": "zh-Hant", "es": "es", "de": "de"}


def translations(section):
    """언어별 번역표 {언어: {한국어 키(또는 Info.plist 키): 번역}}"""
    tables = {}
    for language, name in LANGUAGES.items():
        path = ROOT / "scripts" / "translations" / f"{name}.json"
        if path.exists():
            tables[language] = json.loads(path.read_text()).get(section, {})
    return tables


def catalog(entries, section="app"):
    strings = {}
    others = translations(section)
    for ko in sorted(entries):
        localizations = {
            "en": {"stringUnit": {"state": "translated", "value": entries[ko]}},
            "ko": {"stringUnit": {"state": "translated", "value": INFO_KO.get(ko, ko)}},
        }
        for language, table in others.items():
            if ko in table:
                localizations[language] = {"stringUnit": {"state": "translated", "value": table[ko]}}
        strings[ko] = {"localizations": localizations}
    return json.dumps({"sourceLanguage": "ko", "strings": strings, "version": "1.0"},
                      ensure_ascii=False, indent=2) + "\n"


def used_keys():
    keys = set()
    for path in sorted(APP.glob("Views/*.swift")) + sorted(APP.glob("Store/*.swift")) + sorted(APP.glob("Versus/*.swift")):
        for line in path.read_text().splitlines():
            code = line.split("//")[0]
            for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
                if not re.search(r"[가-힣]", literal):
                    continue
                key, depth, out, i = literal, 0, "", 0
                # \( ... ) → %lld
                while i < len(key):
                    if key.startswith("\\(", i):
                        depth, i, start = 1, i + 2, i + 2
                        while depth:
                            depth += {"(": 1, ")": -1}.get(key[i], 0)
                            i += 1
                        # 문자열 변수는 %@, 나머지(숫자)는 %lld
                        out += "%@" if key[start:i - 1] in STRING_VARIABLES else "%lld"
                    else:
                        out += key[i]
                        i += 1
                keys.add(out)
    return keys


if __name__ == "__main__":
    if "--check" in sys.argv:
        missing = sorted(used_keys() - set(STRINGS))
        unused = sorted(set(STRINGS) - used_keys())
        for key in missing:
            print("표에 없음:", key)
        for key in unused:
            print("코드에 없음:", key)
        for language, table in translations("app").items():
            gaps = sorted(set(STRINGS) - set(table))
            for key in gaps:
                print(f"{language} 번역 없음:", key)
            missing = missing or gaps
        sys.exit(1 if missing else 0)
    (APP / "Localizable.xcstrings").write_text(catalog(STRINGS))
    (APP / "InfoPlist.xcstrings").write_text(catalog(INFO_EN, "info"))
    for language, table in translations("app").items():
        missing = sorted(set(STRINGS) - set(table))
        if missing:
            print(f"{language}: 번역 없음 {len(missing)}개: {missing[:5]}")
    print(f"{len(STRINGS)}개 문구를 썼습니다")
