"""Builds Calorie/BasicFoods.json from USDA's FNDDS survey foods (public domain).

Usage: python3 Tools/make-foods.py surveyDownload.json Calorie/BasicFoods.json
Data: https://fdc.nal.usda.gov/download-datasets (Survey Foods, JSON, October 2024)
"""
import json
import math
import re
import sys

UNSPECIFIED = re.compile(r",? \(?\b(NFS|NS as to [^,)]*)\)?")
SKIP_PORTION = re.compile(r"not specified|guideline|cubic inch|surface inch|linear inch|yields", re.I)
SKIP_CATEGORY = re.compile(r"baby|formula|human milk", re.I)


def clean(text):
    return re.sub(r"\s+", " ", UNSPECIFIED.sub("", text)).strip(" ,")


def main(source, target):
    foods = json.load(open(source))["SurveyFoods"]
    seen, out = set(), []
    # Fully specified foods claim a name first; "not specified" versions only fill gaps.
    exact = {f["description"].lower() for f in foods if not UNSPECIFIED.search(f["description"])}
    for food in foods:
        if SKIP_CATEGORY.search(food["wweiaFoodCategory"]["wweiaFoodCategoryDescription"]):
            continue
        name = clean(food["description"])
        key = name.lower()
        if key in seen or (key in exact and key != food["description"].lower()):
            continue
        # kcal, protein, carbs, fat, fiber, sugar (all grams), sodium (mg)
        amounts = {n["nutrient"]["number"]: n.get("amount") for n in food["foodNutrients"]}
        per100 = [amounts.get(number) for number in ("208", "203", "205", "204", "291", "269", "307")]
        if per100[0] is None:
            continue
        seen.add(key)

        portions, typical = [], None
        for p in sorted(food["foodPortions"], key=lambda p: p["sequenceNumber"]):
            label, grams = p["portionDescription"], p["gramWeight"]
            if "not specified" in label.lower():
                typical = grams
            elif grams > 0 and not SKIP_PORTION.search(label):
                portions.append({"n": clean(label), "g": grams})
        # Offer the portion closest to USDA's assumed amount first.
        if typical and portions:
            usual = min(portions, key=lambda p: abs(math.log(p["g"] / typical)))
            portions.remove(usual)
            portions.insert(0, usual)

        aliases = [clean(a["value"]) for a in food["foodAttributes"]
                   if a.get("foodAttributeType", {}).get("name") == "Additional Description" and a.get("value")]
        item = {"n": name, "v": [round(v or 0, 2) for v in per100], "s": portions}
        aliases = [a for a in aliases if a and a.lower() != key]
        if aliases:
            item["a"] = aliases
        out.append(item)
    json.dump(out, open(target, "w"), ensure_ascii=False, separators=(",", ":"))
    print(len(out), "foods")


main(*sys.argv[1:])
