# Pending languages

`zh_Hans.json` and `zh_Hant.json` are complete machine drafts (native review pending) that are **not shipped yet**: the game needs bundled Noto Sans SC/TC subsets for Chinese on iOS, and no full Noto CJK source font was available during run 20261219-1203. To ship them: obtain `NotoSansSC[wght].ttf` and `NotoSansTC[wght].ttf` (SIL OFL), move both files back to `i18n/ui/`, run `python3 tools/make_cjk_fonts.py --sc … --tc …`, add `fonts/OFL-NotoSansCJK.txt`, then `python3 tools/i18n_build.py` and `tests/test_locales.gd`.
