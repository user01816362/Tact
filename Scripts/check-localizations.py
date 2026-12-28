"""Check catalog placeholders, plural branches and source literals without building."""
import json
import re
from collections import Counter
from pathlib import Path


def placeholders(text):
    return Counter(re.findall(r"%(?:\d+\$)?(lld|@)", text))


def check_catalog(path):
    data = json.loads(path.read_text())
    assert data["sourceLanguage"] == "en", path
    for key, metadata in data["strings"].items():
        localizations = metadata["localizations"]
        for language in {"ar", "en"}:
            if language == "en" and language not in localizations:
                continue  # English SwiftUI literals are the source keys.
            value = localizations[language]
            units = value.get("variations", {}).get("plural")
            if units:
                categories = {"one", "other"}
                if language == "ar":
                    categories.update({"zero", "two", "few", "many"})
                assert set(units) == categories, (path, key)
            for form, item in (units or {"string": value}).items():
                unit = item["stringUnit"]
                assert unit["state"] == "translated" and unit["value"].strip(), (language, key)
                actual = placeholders(unit["value"])
                if language == "ar" and form in {"zero", "one", "two"} and not actual:
                    continue
                assert actual == placeholders(key), (language, key, form)
    return data["strings"]


literal = re.compile(
    r'\b(?:Text|Tab|Button|Label|TextField|Toggle|Section|Picker|ProgressView|Menu|'
    r'ContentUnavailableView|LabeledContent|navigationTitle|accessibilityHint|accessibilityLabel)'
    r'\("([A-Za-z][^"\\]*)"'
)
for folder in [Path("App"), Path("Widget")]:
    catalogs = folder / "Localization"
    entries = check_catalog(catalogs / "Localizable.xcstrings")
    check_catalog(catalogs / "InfoPlist.xcstrings")
    for source in folder.rglob("*.swift"):
        for key in literal.findall(source.read_text()):
            if key not in entries and key not in {"Tact", "Swift", "SHA-256", "Docker Hub", "GitHub Container Registry",
                                                 "OpenAI", "Claude", "Gemini", "namespace/image"}:
                raise SystemExit(f"{source}: Missing catalog entry for {key!r}")
    print(f"{folder} · {len(entries)} interface keys checked")
