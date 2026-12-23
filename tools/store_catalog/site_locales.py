"""The one list of languages for runlumi.app/games.

Paths, hreflang codes and autonyms follow the shared phase-1 spec (docs/i18n-phase1-spec.md in
the RunLumi workspace) and match windows-foundry/site/src/data/locales.ts, so a reader moves
between the four runlumi.app sites with the same language paths.

Phase 1 (owner decision, 2026-12-19) publishes the home page, the category hubs, about and 404
in the first 15 languages. Game pages, privacy and terms stay English. Every translation is
an AI draft (`review="machine"`): each translated page says so in its own language and links
to the English page. Nothing is re-checked by a person until `review` says "human".

hreflang: Google accepts ISO 639-1 plus an optional ISO 3166-1 region, so never es-419 or a
script subtag, and each code belongs to exactly one locale (site_i18n.catalog_problems checks).
"""
from __future__ import annotations

from dataclasses import dataclass

from site_model import BASE

MOUNT = "/games/"


@dataclass(frozen=True)
class Locale:
    path: str                    # URL segment under /games/; "" is the English root. Never change once published.
    lang: str                    # BCP-47 tag for <html lang> and JSON-LD inLanguage
    dir: str                     # "ltr" or "rtl"
    autonym: str                 # the language's name in itself, shown in the footer links
    hreflang: tuple[str, ...]    # codes whose alternate link points to this locale's pages
    og: str                      # og:locale value
    review: str                  # "source" (English), "machine" (AI draft) or "human"
    published: bool
    font: str = ""               # extra Geist subset this language needs ("latin-ext", "cyrillic")
    script: str = ""             # regex class of the native script, for the untranslated-text check

    @property
    def is_source(self) -> bool:
        return self.path == ""

    @property
    def mount(self) -> str:
        """Root-relative home of this language, e.g. /games/de/."""
        return MOUNT + (f"{self.path}/" if self.path else "")

    def href(self, sub: str = "") -> str:
        return self.mount + sub

    def url(self, sub: str = "") -> str:
        return BASE + "/" + (f"{self.path}/" if self.path else "") + sub


CJK = r"\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff"

LOCALES: tuple[Locale, ...] = (
    Locale("", "en", "ltr", "English", ("en", "x-default"), "en_US", "source", True),
    Locale("zh-cn", "zh-CN", "ltr", "中文（简体）", ("zh-CN", "zh"), "zh_CN", "machine", True, script=CJK),
    Locale("es-mx", "es-MX", "ltr", "Español", ("es-MX", "es-US", "es"), "es_MX", "machine", True),
    Locale("hi", "hi-IN", "ltr", "हिन्दी", ("hi",), "hi_IN", "machine", True, script=r"\u0900-\u097f"),
    Locale("ar", "ar", "rtl", "العربية", ("ar",), "ar_AR", "machine", True, script=r"\u0600-\u06ff"),
    Locale("pt-br", "pt-BR", "ltr", "Português (Brasil)", ("pt-BR", "pt"), "pt_BR", "machine", True),
    Locale("id", "id-ID", "ltr", "Bahasa Indonesia", ("id",), "id_ID", "machine", True),
    Locale("fr", "fr-FR", "ltr", "Français", ("fr",), "fr_FR", "machine", True),
    Locale("ja", "ja-JP", "ltr", "日本語", ("ja",), "ja_JP", "machine", True, script=CJK),
    Locale("ru", "ru-RU", "ltr", "Русский", ("ru",), "ru_RU", "machine", True, font="cyrillic",
           script=r"\u0400-\u04ff"),
    Locale("de", "de-DE", "ltr", "Deutsch", ("de",), "de_DE", "machine", True),
    Locale("ko", "ko-KR", "ltr", "한국어", ("ko",), "ko_KR", "machine", True, script=r"\uac00-\ud7af"),
    Locale("tr", "tr-TR", "ltr", "Türkçe", ("tr",), "tr_TR", "machine", True, font="latin-ext"),
    Locale("vi", "vi-VN", "ltr", "Tiếng Việt", ("vi",), "vi_VN", "machine", True, font="latin-ext"),
    Locale("it", "it-IT", "ltr", "Italiano", ("it",), "it_IT", "machine", True),
    Locale("pl", "pl-PL", "ltr", "Polski", ("pl",), "pl_PL", "machine", True, font="latin-ext"),
)

SOURCE = LOCALES[0]


def published() -> list[Locale]:
    return [loc for loc in LOCALES if loc.published]


def translated() -> list[Locale]:
    """Published languages other than English."""
    return [loc for loc in LOCALES if loc.published and not loc.is_source]


def by_path(path: str) -> Locale:
    return next(loc for loc in LOCALES if loc.path == path)
