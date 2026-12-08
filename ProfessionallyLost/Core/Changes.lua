-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
    { version = "1.10.1", summary = "긴급 수정: 전문 기술 창이 가이드를 닫은 경우, 다시 불러오기 후 가이드가 다시 열리지 않습니다.", sections = {
        { "Fixed", {
            "가이드: 전문 기술 창을 닫으면 다시 불러오기 후에도 가이드가 닫힌 채로 유지됩니다",
        } },
    } },
    { version = "1.10.0", summary = "'가이드용 구매' 버튼이 기본 상인 창 안으로 이동하며, 끌 수 있는 설정이 추가되었습니다.", sections = {
        { "New", {
            "설정: '가이드용 구매' 버튼 끄기",
        } },
        { "Fixed", {
            "가이드: 품절된 도안 카드가 재료를 구할 수 없는 제작법을 더 이상 추천하지 않습니다",
            "상인: '가이드용 구매'가 더 이상 상인·되사기 탭을 가리지 않습니다",
        } },
    } },
    { version = "1.9.1", summary = "1.9.0 업데이트 후 일부 플레이어에게 발생한 오류에 대한 긴급 수정입니다.", sections = {
        { "Fixed", {
            "가이드: 마지막 계획에 가이드에서 빠진 제작법이 있어도 업데이트 후 오류가 나지 않습니다",
        } },
    } },
}
