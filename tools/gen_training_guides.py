#!/usr/bin/env python3
"""Build the nine Phase 7.2 user guides as printable PDFs.

Why generate rather than write nine documents by hand: eight of the nine guides are
the same three lessons at a different level of the hierarchy, and the ninth is the
Admin view. Copying that nine times means nine places for a screen name to go stale.
Here the *content* is data — one lesson per task, parameterised by level — and the
renderer is one function. A guide is a page of plain sentences and numbered steps in
the language a soul-winner actually speaks, not a manual.

Screenshots: [`TAKE_SCREENSHOTS.md`](TAKE_SCREENSHOTS.md) lists the ones to capture
from the demo tenant and where each belongs. Until they are captured a guide renders
a labelled placeholder box, because a printed guide with a hole is honest and a guide
with a wrong picture is not.

Usage:
    python3 tools/gen_training_guides.py            # writes all nine
    python3 tools/gen_training_guides.py --check    # fails if any is out of date
    python3 tools/gen_training_guides.py --list

Requires reportlab (a venv is fine: `python3 -m venv .venv && .venv/bin/pip install
reportlab`). CI does not run this; it runs `--check`, which only needs the source
module and the committed PDFs.
"""

from __future__ import annotations

import argparse
import hashlib
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "training" / "guides"

# --------------------------------------------------------------------------- model


class Guide:
    """One audience's guide: a title, who it is for, then three lessons."""

    def __init__(self, slug, title, audience, account, scope, lessons, extra=()):
        self.slug = slug
        self.title = title
        self.audience = audience
        self.account = account
        self.scope = scope
        self.lessons = lessons
        self.extra = list(extra)


class Lesson:
    """One of the three lessons every guide must teach.

    `steps` are (instruction, why-it-matters). The "why" is not decoration: a guide
    that says "tap Save" teaches a tap, and one that says "tap Save — the sheet
    closes at once because it is already saved on the phone" teaches a habit.
    """

    def __init__(self, title, intro, steps, screenshot=None):
        self.title = title
        self.intro = intro
        self.steps = steps
        self.screenshot = screenshot


def _convert_lesson(where: str, extra_step: str | None = None) -> Lesson:
    steps = [
        (
            "Tap Converts, then the + button.",
            "This is the New Decision form. It is the same form at every level, "
            "because a convert is a convert whoever registers them.",
        ),
        (
            "Type the person's full name.",
            "Ask them how they write it. A name spelled the way it sounds is a "
            "person the follow-up worker cannot find again.",
        ),
        (
            "Add their phone number, with the WhatsApp number if it is different.",
            "This is the number the follow-up worker will call. A wrong digit here "
            "is a person nobody visits.",
        ),
        (
            "Add where they live.",
            "Street and area are enough. It is how a visit is planned, and it is "
            "the first thing erased when somebody asks to be forgotten.",
        ),
        (
            "Choose their language.",
            "So that the messages they receive are in a language they read.",
        ),
        (
            f"Check the unit says {where}.",
            "It is pre-filled with your unit. Leave it unless your leader has told "
            "you otherwise — a convert filed under the wrong unit lands on the "
            "wrong leader's dashboard.",
        ),
        (
            "Tick the consent box, having read it to them.",
            "This is required and the app will not save without it. The person "
            "must agree to their details being kept. It is also the church's "
            "protection: it shows what was agreed, and when.",
        )
        + ((extra_step, "") if extra_step else ()),
        (
            "Tap Save.",
            "The sheet closes immediately. That is not an error: the record is "
            "saved on the phone first and sent by itself. Watch the badge at the "
            "top — \"1 to sync\" means it is waiting, and it clears on its own.",
        ),
        (
            "Find the person again in Converts.",
            "If you cannot find them, do not add them again — that is how "
            "duplicates happen. Check the search, then ask your parish pastor.",
        ),
    ]
    return Lesson(
        "How to add a convert",
        "A convert is someone you have just led to Christ. Add them the same day, "
        "while you still remember the street.",
        steps,
        screenshot="form-new-convert.png",
    )


def _members_lesson(level: str) -> Lesson:
    steps = [
        (
            "Open Members.",
            "This list is people who are already part of the church, not new "
            "decisions. The two lists are kept apart on purpose.",
        ),
        (
            "Tap the + button to add someone new.",
            "Name, phone, address, language — the same details as a convert.",
        ),
        (
            "Before adding, search the list for their name or number.",
            "If they are already there, stop. Adding them twice means they are "
            "counted twice and visited twice.",
        ),
        (
            "If the person was a convert who has now settled in the church, do "
            "not add them as a member.",
            "Open their convert record instead and use Promote to member. That "
            "keeps their history — who won them, who followed them up — under one "
            "name. Adding a member instead splits one person into two records.",
        ),
        (
            "Save, then check the count on the dashboard has gone up by one.",
            "The dashboard is how you know the record reached the server rather "
            "than sitting in a queue.",
        ),
    ]
    return Lesson(
        "How to add members",
        "Members are the people already in the church. A convert becomes a member "
        "by being promoted, not by being re-entered.",
        steps,
        screenshot="members-list.png",
    )


def _dashboard_lesson(
    level_desc: str, reading: list[tuple[str, str]], screenshot: str = "dashboard.png"
) -> Lesson:
    steps = [("Open Dashboard.", level_desc)] + reading + [
        (
            "Read down, then act on one number.",
            "A dashboard read for two minutes and acted on once is worth more "
            "than one read for twenty and acted on never.",
        ),
    ]
    return Lesson(
        "How to read your dashboard",
        "Every number on this screen is about people, and each one is a decision "
        "waiting to be made.",
        steps,
        screenshot=screenshot,
    )


PARISH_READING = [
    (
        "Total converts is everyone in your parish.",
        "For a parish, direct and total are the same number: there are no "
        "parishes underneath you. If yours differ, somebody has registered a "
        "convert at a level above the parish — ask your area leader.",
    ),
    (
        "Contacted within 24h is the share somebody spoke to yesterday.",
        "Below half is the number to act on this week, before anything else.",
    ),
    (
        "Follow-up completion is done divided by due.",
        "If it is low, the problem is usually the list, not the people: look at "
        "Today.",
    ),
    (
        "Neglected converts is the one to act on.",
        "These are people nobody has contacted in a week. This is your Saturday.",
    ),
    (
        "Baptised % and Planted % show movement, not size.",
        "A parish of twelve where nine are planted is doing better than a parish "
        "of forty where four are.",
    ),
]

LEADER_READING = [
    (
        "Direct is what was registered under your own unit.",
        "It is usually a small number, and it is never the one to report.",
    ),
    (
        "Total is your unit and everything underneath it.",
        "This is the number a leader is responsible for.",
    ),
    (
        "On the demo tenant a country leader sees 2 direct and 126 total.",
        "Both are right. Reading the wrong column is the most common mistake in "
        "the first week, and it is the first thing to check when somebody says "
        "the numbers are wrong.",
    ),
    (
        "Open Units and pick the child with the lowest completion.",
        "Three taps takes a country leader to the parish that is behind. That is "
        "what the hierarchy is for.",
    ),
]


def build_guides() -> list[Guide]:
    guides = [
        Guide(
            "soul-winner",
            "Go-Ye for soul-winners",
            "For the person who goes out and leads people to Christ.",
            "soulwinner@goye.test",
            "You register converts under your own parish.",
            [
                _convert_lesson("your parish"),
                Lesson(
                    "How to add members",
                    "Soul-winners usually do not add members. Know where it is, "
                    "and know when to leave it to the parish.",
                    [
                        (
                            "Open Members to see who is already in the church.",
                            "Search before you add. If the person you are talking "
                            "about is already there, they do not need adding.",
                        ),
                        (
                            "If you are asked to add a member, use the + button "
                            "exactly as in the convert form.",
                            "The parish pastor may prefer to do this themselves. "
                            "Ask.",
                        ),
                        (
                            "If the person was converted recently, tell the parish "
                            "pastor instead of adding them.",
                            "They are promoted from their convert record, so the "
                            "history stays in one place.",
                        ),
                    ],
                    screenshot="members-list.png",
                ),
                Lesson(
                    "How to read your dashboard",
                    "A soul-winner's dashboard is mostly about their own work.",
                    [
                        (
                            "Open Dashboard.",
                            "It shows your parish, and the people you have "
                            "registered are part of it.",
                        ),
                        (
                            "Neglected converts is the list that matters most to "
                            "you.",
                            "If somebody you won has not been contacted in a "
                            "week, you are the one who knows their street.",
                        ),
                        (
                            "Tell your follow-up worker when you see a name you "
                            "know needs a visit.",
                            "The app tells them there is work; only you can tell "
                            "them which visit is easy.",
                        ),
                    ],
                    screenshot="dashboard.png",
                ),
            ],
            extra=[
                Lesson(
                    "Working with no network",
                    "The street corner where somebody says yes is often the place "
                    "with the worst signal. That is expected, and nothing is lost.",
                    [
                        (
                            "Keep using the form as normal; it does not need a "
                            "network.",
                            "The record is written to the phone first.",
                        ),
                        (
                            "Watch the badge: \"Offline\" means nothing is waiting; "
                            "\"Offline · 2 to sync\" means two records are waiting.",
                            "Those two records are safe on the phone.",
                        ),
                        (
                            "Do not uninstall the app to fix a stuck badge.",
                            "Uninstalling deletes the waiting records. That is the "
                            "only thing here that loses data.",
                        ),
                    ],
                    screenshot="sync-badge-offline.png",
                ),
            ],
        ),
        Guide(
            "follow-up-worker",
            "Go-Ye for follow-up workers",
            "For the person who calls, prays with and visits new converts.",
            "followup@goye.test",
            "You work from Today, in your parish.",
            [
                Lesson(
                    "How to add a convert",
                    "You will sometimes be the first person to meet somebody new.",
                    _convert_lesson("your parish").steps,
                    screenshot="form-new-convert.png",
                ),
                Lesson(
                    "Today is your working list",
                    "Not the convert list — Today is who is due now.",
                    [
                        (
                            "Open Today.",
                            "It shows everyone due today and everyone overdue. "
                            "Overdue first.",
                        ),
                        (
                            "Tap a person to see their phone, their address, and "
                            "how long since anyone contacted them.",
                            "That last number tells you how urgent this call is.",
                        ),
                        (
                            "Call, pray, or visit. Then tap Done.",
                            "Do it before you move to the next name, while you "
                            "remember.",
                        ),
                        (
                            "Write one line of outcome and save.",
                            "The app refuses a tick with no note. That note is "
                            "what the next worker reads in a month's time.",
                        ),
                        (
                            "If somebody cannot be reached, leave the task open "
                            "and tell the parish pastor.",
                            "Marking it done to clear the list hides a person who "
                            "needs help.",
                        ),
                    ],
                    screenshot="followup-today.png",
                ),
                Lesson(
                    "How to add members",
                    "A convert who settles in becomes a member — by promotion.",
                    [
                        (
                            "Open the convert's record and look for Promote to "
                            "member.",
                            "It appears once they are Planted.",
                        ),
                        (
                            "Only the parish pastor should promote. Tell them.",
                            "It changes what the person is counted as.",
                        ),
                        (
                            "Add a member directly only for somebody who was "
                            "never a convert in the app.",
                            "Search first: a duplicate member is a person visited "
                            "twice and counted twice.",
                        ),
                    ],
                    screenshot="members-list.png",
                ),
                _dashboard_lesson(
                    "Your dashboard is the parish's, and the first number to read "
                    "is follow-up completion.",
                    PARISH_READING,
                ),
            ],
        ),
        Guide(
            "parish-pastor-admin",
            "Go-Ye for parish pastors and parish admins",
            "For the person responsible for one parish.",
            "parish.leader@goye.test",
            "One parish, everything in it, and nobody underneath you.",
            [
                _convert_lesson("your parish"),
                _members_lesson("parish"),
                _dashboard_lesson(
                    "A parish pastor's direct and total are the same number. "
                    "Check that they are.",
                    PARISH_READING,
                ),
            ],
            extra=[
                Lesson(
                    "Promoting a convert to a member",
                    "This is the one action that changes a person's status without "
                    "creating a second record.",
                    [
                        (
                            "Open Converts and find the person.",
                            "Search by name or phone rather than scrolling.",
                        ),
                        (
                            "Open their record and check they are not already a "
                            "member.",
                            "If they are, you have found a duplicate: stop and ask "
                            "the helpdesk before deleting anything.",
                        ),
                        (
                            "Tap Promote to member.",
                            "They now appear in Members, and their history stays "
                            "under one name.",
                        ),
                    ],
                    screenshot="convert-promote.png",
                ),
            ],
        ),
    ]

    leader_levels = [
        ("area", "area leaders", "Area 1 Zone 1", "the parishes under your area"),
        ("zone", "zone leaders", "Zone 1 NG", "the areas under your zone"),
        (
            "province",
            "province leaders",
            "Nigeria Province 1",
            "the zones under your province",
        ),
        ("region", "region leaders", "Lagos Region", "the provinces under your region"),
        ("country", "country leaders", "Nigeria", "the regions under your country"),
    ]
    for slug, who, unit, below in leader_levels:
        guides.append(
            Guide(
                f"{slug}-leader",
                f"Go-Ye for {who}",
                f"For the leader responsible for {below}.",
                f"{slug}.leader@goye.test",
                f"You are responsible for {below}.",
                [
                    _convert_lesson("your own unit"),
                    _members_lesson(slug),
                    _dashboard_lesson(
                        "Read direct first, then total. The second is the one you "
                        "are answerable for.",
                        LEADER_READING,
                    ),
                ],
                extra=[
                    Lesson(
                        "Finding the parish that is behind",
                        "A leader's job on this app is to find the one place that "
                        "needs help, quickly.",
                        [
                            (
                                "Open Units.",
                                "You see the units directly under yours.",
                            ),
                            (
                                "Open the one whose completion rate is lowest.",
                                "Its dashboard is exactly what its own leader "
                                "sees.",
                            ),
                            (
                                "Go down again until you reach a parish.",
                                "Three taps from a country is enough.",
                            ),
                            (
                                "Act on what you find: a call, a visit, or a "
                                "trainer.",
                                "The dashboard does not fix anything by being "
                                "read.",
                            ),
                        ],
                        screenshot="units-drill-down.png",
                    ),
                ],
            )
        )

    guides.append(
        Guide(
            "admin",
            "Go-Ye for administrators",
            "For head office: the whole country, and the SMS budget.",
            "admin@goye.test",
            "Admin has no unit — you see everything.",
            [
                _convert_lesson("your own unit"),
                _members_lesson("admin"),
                _dashboard_lesson(
                    "Admin's direct count is conversions registered at head "
                    "office itself — a handful, never the number to quote. Total "
                    "is the whole deployment.",
                    [
                        (
                            "Total converts is everyone, everywhere.",
                            "For Admin this is the only total that means anything.",
                        ),
                        (
                            "Open Units to reach any country, region, province, "
                            "zone, area or parish.",
                            "Admin is the only role that can create a country.",
                        ),
                        (
                            "Open the KPI report to read a quarter, country by "
                            "country.",
                            "Pick the year and quarter, and the report shows that "
                            "period's decisions, tracts shared and opened, "
                            "contact within 24 hours, follow-up against its 60% "
                            "target, baptisms and plantings within six months, "
                            "and the roll-up by country and region. The download "
                            "button saves it as a spreadsheet for a meeting.",
                        ),
                        (
                            "Open Messages for the SMS budget and its usage.",
                            "Every login code costs money. A parish asking for five "
                            "codes in a minute is a budget line, and a training "
                            "session with the wrong numbers is the usual cause.",
                        ),
                        (
                            "Do not use Admin to fix a parish's records.",
                            "Admin is for structure and oversight. Record fixes "
                            "belong to the parish that owns them, and every action "
                            "is on the audit trail.",
                        ),
                    ],
                    screenshot="admin-messages.png",
                ),
            ],
        )
    )
    return guides


# ------------------------------------------------------------------------ renderer


def _styles():
    from reportlab.lib import colors
    from reportlab.lib.styles import ParagraphStyle
    from reportlab.lib.units import mm

    navy = colors.HexColor("#12263F")
    return {
        "title": ParagraphStyle(
            "title", fontName="Helvetica-Bold", fontSize=24, leading=28, textColor=navy
        ),
        "subtitle": ParagraphStyle(
            "subtitle", fontName="Helvetica", fontSize=12, leading=17, spaceAfter=4 * mm
        ),
        "h2": ParagraphStyle(
            "h2",
            fontName="Helvetica-Bold",
            fontSize=15,
            leading=19,
            spaceBefore=6 * mm,
            spaceAfter=2 * mm,
            textColor=navy,
        ),
        "body": ParagraphStyle(
            "body", fontName="Helvetica", fontSize=11.5, leading=16, spaceAfter=2.5 * mm
        ),
        "step": ParagraphStyle(
            "step", fontName="Helvetica", fontSize=11.5, leading=16, leftIndent=7 * mm
        ),
        "why": ParagraphStyle(
            "why",
            fontName="Helvetica-Oblique",
            fontSize=10,
            leading=14,
            leftIndent=7 * mm,
            textColor=colors.HexColor("#40506A"),
            spaceAfter=3 * mm,
        ),
        "small": ParagraphStyle(
            "small", fontName="Helvetica", fontSize=9, leading=12, textColor=colors.HexColor("#5A6A80")
        ),
    }


def render(guide: Guide, path: pathlib.Path) -> None:
    from reportlab.lib import colors
    from reportlab.lib.pagesizes import A5
    from reportlab.lib.units import mm
    from reportlab.platypus import (
        Flowable,
        KeepTogether,
        PageBreak,
        Paragraph,
        SimpleDocTemplate,
        Spacer,
    )

    st = _styles()

    class ScreenshotPlaceholder(Flowable):
        """A labelled hole where a screenshot goes.

        Deliberately visible: a printed guide with an empty box tells the reader
        "look at your own screen here", and tells us the picture is missing. A
        grey rectangle pretending to be a screenshot does neither.
        """

        def __init__(self, name):
            super().__init__()
            self.name = name
            self.width = 95 * mm
            self.height = 42 * mm

        def draw(self):
            c = self.canv
            c.saveState()
            c.setStrokeColor(colors.HexColor("#9AA7B8"))
            c.setDash(3, 3)
            c.setLineWidth(1)
            c.rect(0, 0, self.width, self.height)
            c.setFillColor(colors.HexColor("#6B7A8F"))
            c.setFont("Helvetica", 8.5)
            c.drawCentredString(self.width / 2, self.height / 2 + 4, "Screenshot to insert")
            c.setFont("Helvetica-Oblique", 8.5)
            c.drawCentredString(self.width / 2, self.height / 2 - 8, self.name)
            c.restoreState()

    story = [
        Paragraph(guide.title, st["title"]),
        Paragraph(guide.audience, st["subtitle"]),
        Paragraph(guide.scope, st["body"]),
        Paragraph(
            "Demo account: <b>%s</b> — password <b>DemoTrain2026</b>. "
            "The same password works for every demo account."
            % guide.account,
            st["small"],
        ),
    ]

    sections = list(guide.lessons) + list(guide.extra)
    for number, lesson in enumerate(sections, start=1):
        block = [Paragraph(f"{number}. {lesson.title}", st["h2"]),
                 Paragraph(lesson.intro, st["body"])]
        if lesson.screenshot:
            block.append(Spacer(1, 2 * mm))
            block.append(ScreenshotPlaceholder(lesson.screenshot))
            block.append(Spacer(1, 3 * mm))
        story.append(KeepTogether(block))
        for index, (instruction, why) in enumerate(lesson.steps, start=1):
            story.append(Paragraph(f"<b>{index}.</b> {instruction}", st["step"]))
            if why:
                story.append(Paragraph(why, st["why"]))

    story += [
        PageBreak(),
        Paragraph("If something goes wrong", st["h2"]),
        Paragraph(
            "Every screen has <b>Help &amp; Support</b> — in the sidebar on a "
            "computer, under <b>More</b> on a phone. It answers the five questions "
            "people ask most, and it works with no network.",
            st["body"],
        ),
        Paragraph(
            "For anything else, use the WhatsApp button on that screen. Say which "
            "screen you were on and what you expected. Never send a convert's name, "
            "phone number or address.",
            st["body"],
        ),
        Paragraph(
            "Do not delete a record to fix a mistake. Ask first: deleting erases a "
            "person's details everywhere and cannot be undone.",
            st["body"],
        ),
        Spacer(1, 6 * mm),
        Paragraph(
            "This guide is generated from <font face='Courier'>tools/gen_training_guides.py"
            "</font>; regenerate rather than editing the PDF. Photographs and "
            "screenshots are listed in TAKE_SCREENSHOTS.md.",
            st["small"],
        ),
    ]

    doc = SimpleDocTemplate(
        str(path),
        pagesize=A5,
        leftMargin=16 * mm,
        rightMargin=16 * mm,
        topMargin=16 * mm,
        bottomMargin=16 * mm,
        title=guide.title,
        author="Go-Ye",
    )
    doc.build(story)


def digest() -> str:
    """A fingerprint of the content, so `--check` can tell if a PDF is stale."""
    parts = []
    for guide in build_guides():
        parts.append(guide.slug)
        parts.append(guide.title)
        parts.append(guide.audience)
        parts.append(guide.scope)
        for lesson in list(guide.lessons) + list(guide.extra):
            parts.append(lesson.title + lesson.intro + str(lesson.screenshot))
            for instruction, why in lesson.steps:
                parts.append(instruction + why)
    return hashlib.sha256("\n".join(parts).encode()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()

    guides = build_guides()

    if args.list:
        for guide in guides:
            print(f"{guide.slug:20} {guide.title}")
        print(f"\n{len(guides)} guides, content fingerprint {digest()[:16]}")
        return 0

    if args.check:
        marker = OUT / "CONTENT.sha256"
        if not marker.exists():
            print(f"FAIL: {marker.relative_to(ROOT)} is missing — run the generator")
            return 1
        recorded = marker.read_text().strip()
        if recorded != digest():
            print(
                "FAIL: the guides' content has changed since the PDFs were built.\n"
                f"  committed: {recorded[:16]}\n  now:       {digest()[:16]}\n"
                "Run tools/gen_training_guides.py and commit the PDFs."
            )
            return 1
        missing = [g.slug for g in guides if not (OUT / f"{g.slug}.pdf").exists()]
        if missing:
            print(f"FAIL: missing PDFs: {missing}")
            return 1
        print(f"training guides: {len(guides)} PDFs, content fingerprint {recorded[:16]} — OK")
        return 0

    try:
        import reportlab  # noqa: F401
    except ImportError:
        print(
            "gen_training_guides: reportlab is not installed. It is deliberately not\n"
            "a CI dependency — the PDFs are committed. To rebuild:\n"
            "  python3 -m venv .venv && .venv/bin/pip install reportlab\n"
            "  .venv/bin/python tools/gen_training_guides.py"
        )
        return 77

    OUT.mkdir(parents=True, exist_ok=True)
    for guide in guides:
        path = OUT / f"{guide.slug}.pdf"
        render(guide, path)
        print(f"wrote {path.relative_to(ROOT)} ({path.stat().st_size // 1024} kB)")
    (OUT / "CONTENT.sha256").write_text(digest() + "\n")
    print(f"\n{len(guides)} guides, content fingerprint {digest()[:16]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
