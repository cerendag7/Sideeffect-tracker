"""General possible causes of a symptom, by category: medicines, health, daily life.

The same list for every symptom. It is shown next to the side-effect report so the user does
not think a medicine is the only possible reason, and it is what the app shows when the
symptom-specific causes (Student 2, Gemini) cannot be made. It never names a diagnosis.
"""

GENERAL_CAUSES = [
    {"category": "medicines", "title": "Medicines", "causes": [
        "A new medicine, or a new dose of an old one",
        "Stopping a medicine suddenly",
        "Two medicines that affect each other",
        "Medicines bought without a prescription: painkillers, cold medicines",
        "Herbal products, vitamins and supplements",
    ]},
    {"category": "health", "title": "Health", "causes": [
        "An infection such as a cold or the flu",
        "A long-term illness that changes",
        "Hormonal changes: period, pregnancy, menopause",
        "An allergy",
        "Low blood sugar after a missed meal",
    ]},
    {"category": "daily_life", "title": "Daily life", "causes": [
        "Not enough sleep",
        "Stress or worry",
        "Not drinking enough water",
        "Alcohol",
        "Too much caffeine, or stopping it suddenly",
        "Heavy exercise or physical work",
        "Hot weather or long time in the sun",
        "Long hours at a screen",
    ]},
]

NOTE = ("Symptoms can have many causes. This list is general and is not a diagnosis; "
        "talk to your doctor if a symptom continues or worries you.")


def possible_causes():
    return {"categories": GENERAL_CAUSES, "note": NOTE}
