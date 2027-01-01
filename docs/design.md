# Habitt v2 — Design

How Habitt looks and why, so new screens match the ones we have. The values come
from the code, which wins if this file and the code disagree. The
[Figma file](https://www.figma.com/design/O6558bnOyzKvYd5JQBvKtk/Habit-Tracker_v2)
(page "Ui Kit" has the components, page "Design" the screens) and the
website screenshots are older than the app in places (paywall prices, the details
page's edit button, the 7D/30D/ALL selector), so check the code before copying them.

## Principles

1. **The habit is the hero.** Colour is spent on what the user did. Everything around
   it is black, white and grey.
2. **Flat and quiet.** No shadows, no decoration. Depth comes from two backgrounds and
   a 1px border. The only exceptions are the liquid glass nav bar and the round settings
   button.
3. **One loud thing per screen.** At most one gradient or illustrated surface is visible
   at a time (streak card, recap card, Plus card, Habitt Sync card).
4. **Say it in one line.** A number, a short label, and at most one sentence. Never join two
   facts with a middle dot ("Read · 10 of 36 days"): give the second its own grey line.
5. **Encourage, never scold.** Misses are shown honestly, without red alarm walls or
   guilt. A bad week still gets a next step.
6. **Never invent certainty.** When there is too little data, say so and say what is
   missing. Don't show 0% or an empty chart.
7. **Light and dark are equals.** Design both. Dark is not an inverted light.

## Colour

Always read colours from [`ColorProvider`](../lib/providers/color_provider.dart)
(`cp.*`), never literal hex. Base values live in
[`color_service.dart`](../lib/services/color_service.dart).

| Role | Light | Dark | Use |
|---|---|---|---|
| `bg` | `#FFFFFF` | `#0C0C0C` | Page background, stat cards |
| `habitBg` | `#F4F4F4` | `#181818` | Second background, chart containers |
| `widget` | `#FFFFFF` | `#202020` | Cards standing on `habitBg` |
| `field` | `#F4F4F4` | `#202020` | Inputs, month header, icon circles |
| `habitIconBg` | `#F1F1F1` | `#2F3030` | Emoji circle of a habit |
| `border` | `#EDECEC` | `#2F3030` | 1px card border |
| `text` | `#0C0C0C` | `#FFFFFF` | Titles, values |
| `greyText` | `#7A7C81` | `#7A7C81` | Body and secondary text |
| `lightGreyText` | `#A4A7AE` | `#8C909E` | Captions, axis labels, inactive |
| `secondaryButton` | `#E2E3E6` | `#414347` | Secondary buttons |
| `disabled` | `#DCDCDC` | `#464646` | Disabled, empty tracks |
| `pill` | `#0C0C0C` | `#202020` | Selected day |

### Colour has meaning

| Colour | Means | Never use it for |
|---|---|---|
| `main` (accent: `#02D382` / `#11F29B` in Habitt) | Done, selected, primary action | Decoration |
| `mainTint` / `mainBorder` (10 % / 20 %) | Soft fill and border of done things | |
| `mid` `#FFB764` | Partly done | Warnings |
| `fail` `#FF6464` | Missed, destructive | A lower number than last month |
| `orange100/200/300` and the streak gradient | Streaks | Anything else |
| Ice blue (`blueCircle`) | A streak at risk | Information |

- The accent follows the user's theme ([`themes.md`](themes.md)). Check a new screen
  with at least one non-green theme.
- Text on an accent button is `cp.bg`. Text on a destructive button is white.
- Colour is never the only signal: pair it with a number, a word or an icon.
- `lightGreyText` on light backgrounds is about 2.4:1. Keep it to captions that repeat
  something. A sentence the user has to read is `greyText` or `text`.

## Type

One family, **Satoshi**. In use, `w500` is "bold": titles, values and buttons are
`w500`, the rest `w400`. `w700` (Black) is only for the big streak number.

| Size / weight | Use |
|---|---|
| 40 / 700 | Streak number |
| 32 / 500 | Name on Home, login title |
| 22 / 500 | Page and section titles, large values |
| 18 / 500 | Large buttons, dialog titles. 18 / 400 grey: the greeting |
| 16 / 500 | Habit name, card title, card value |
| 16 or 14 / 400 | Body, line height 1.35 |
| 13 / 400 | Captions, card labels, axis labels |
| 12 | Nav labels, compact selector. Nothing smaller, except 11 on dense chart axes |

Numbers lead: the value is larger or darker than its label. Sentence case everywhere.

## Shape and space

- Radius **24** for cards, buttons, fields and chart containers, **32** for the streak
  card, **100** for pills and circles.
- Page side padding **16**. Card padding **16** (stat cards 14 × 12).
- **32** between sections (Calendar), 20 from a section title to its content, 10
  between cards in a grid, 8 between tight items.
- Leave 145 at the bottom of a tab page so the nav bar never covers content.
- Touch targets are at least 44 × 44, also when the icon is 14.

### Two backgrounds

A page is either all `bg`, or split: Home is `bg` on top and `habitBg` below, habit
details the other way round. A card takes the opposite tone: `bg` + border on a `bg`
page, `widget` + border on `habitBg`. Charts sit in a `habitBg` container without a
border.

Insights has a rule by what a card is for (`insight_parts.dart`):

| Card | Look | For |
|---|---|---|
| `HabitTintCard` | A flat, light shade of the habit's emoji (16 % light, 24 % dark), the accent for a grey emoji | The one thing to do now: the focus, this week's idea, a new result. One per page |
| `InsightBox`, `InsightCard(fill: true)` | Filled without a border: `habitBg`, in the dark one step lighter (`field`) | What the app found out: lists, charts, notes |
| `InsightCard` | `bg` + border | What opens another page or has a switch |

`GoalSuggestionCard` keeps the weekly sheet's look everywhere. Circles, rings and lines
inside pick their colour from the card around them (`InsightSurface`), so don't pass one.

**No grey on a coloured card.** Second text, secondary buttons, missed days, outlines,
dividers and bar tracks take a soft shade of the card's own colour: read them from
`InsightTones.of(context)`, which gives the usual greys on a plain card. Each has a fixed
contrast with the card (text 5:1 light, 6:1 dark), so every emoji colour reads the same.
Buttons outside the card stay grey.

## Components

Reuse these before drawing something new.

| Need | Widget |
|---|---|
| Button | `NewDefaultButton`: 52 high, 36 small, 44 inside a banner |
| Round button | `NewCircleButton`: 46, border |
| Two to four options | `MultipleOptionSelector`: 46, or 32 `compact` beside a title. With three or more, labels of one or two short words |
| Options with a description | `ChoiceOption` cards: a radio to pick one, a checkbox to pick several |
| Small stat | `StatCard`: 34 icon circle (icon or habit emoji), label 13, value 16, optional grey line under it. In a pair use `InsightGrid`: one column on narrow screens or with large text |
| Large stat | `CompletionRate`: 44 icon circle, value 22, label 16 |
| Bars over time | `CompletionBarChart`: the current bar in full `main`, the others faded |
| Line over time | `StrengthChart`: 2.5 line, area fading from 25 % |
| Score | `StrengthRing` |
| Days of a month | Consistency calendar: 38 circles, `main` in five strengths |
| Card that asks or offers | `SupportBanner`: 42 icon circle, title 16, text 14, one button, dismiss |
| Habit | `NewHabitWidget`: 42 emoji circle, name 16, meta 13 |
| A suggestion's answers | `AnswerButtons`: 44, "Not now" (or "Keep 20m", which says what stays) and one short verb, side by side; Undo small on the right afterwards |
| An evening offer in the details | `LighterDayCard`: 42 icon circle on the left that says why: ice on light blue, falling arrow or moon |
| Lighter goals for several habits | `LighterEveningCard`: border without a fill, 42 emoji circle, name 16 with the Optional tag, the habit card's line ("18m / 30m", also "0m / 40m"; the usual goal in `main` only once today's is lowered), `LighterDayGoalSelector`, then a grey line on the left and one 44 button on the right |
| Two rates to compare | `RatePair`: a bar in `main`, the one below faded |
| Days of a focus | `FocusDays`: rounded cells, `main` done, orange partly, grey missed, outlined ahead, always with a legend |
| Logged values against a goal | `GoalDaysChart`: a bar per day, dashed line for the old goal, solid for the new; answering moves one onto the other, leaving one solid line |
| A total to be proud of | `CountUp`: counts up once, stands still with reduced motion |

- **Habits are shown with their emoji** in a circle, everywhere. Don't replace it with
  a colour or an initial.
- Icons are thin line SVGs from `assets/images/new-svg/`, 16, 20, 24 or 28, tinted from
  `cp`. Streak and stat icons are full colour.
- **One primary button per view.** The rest are secondary or plain text.
- **Log out and Delete account** are in the profile sheet and nowhere else, below the
  fields. Every confirmation says what stops and what stays; turning off a sync option
  says that you stay logged in.
- The user's photo, or without one the first letter of their name, is `ProfileAvatar`.
- Pages about the account open with the bloom from the button that was tapped
  (`BloomRoute`). The story of a year opens with the same glow, nothing else does.
- Button labels are one short verb and must fit in German (see `CLAUDE.md`).

### Loud surfaces

Gradient cards are for the few moments that deserve it: the streak card (orange) and
Plus or Habitt Sync (blue to green, white text, one large faint icon cut off at the
edge). They look the same in light and dark. White text needs a dark enough part of
the gradient behind it. New features don't get a gradient of their own. The Plus screen of the What's
new popup reuses the Habitt Sync gradient (`habittSyncGradient`); `PlusBadge` is a darker
version of it, so that white text on it keeps 4.5:1.

The recap card (`HabitRecapCard`: Calendar, Insights and the recap page) and the Home
insight card are the exceptions: they belong to a habit, so their gradient is made from
that habit's emoji. `EmojiColors` reads the strongest colour of the emoji and a neighbouring
one, and picks how dark they are by contrast, so white text is readable on every colour.
Yellow and orange go from red orange to gold (dark yellow is brown), and a black, white
or grey emoji gets the usual blue to green. The name is 32 / 500 (26 or 22 when long) and
the emoji 96 (116 on the recap page), without its circle. How the habit improved goes in a
white chip ("21 → 26 days") with the period it is compared with after it. Without Plus the
card is blue to green and several emojis take turns.

A yearly recap is about the year, not one habit (`YearRecapCard`: Home, Insights and its
page). It is always blue to green, with the year in white digits of 132 / 700 (96 on Home),
one up and one down, and a habit's emoji in a white circle in each gap. Under it on the
page the habit of the year is flat, in a `HabitTintCard`.

### Cards that open something

Flat, like everything else: no edge, no shadow, no press movement, and the app's usual
chevron (`CardChevron`, in a `TapCard`), never an arrow. White on a gradient, the text
colour on a plain card. It sits top right on the recap card, at the end of the plain
**Insights** row on Calendar and centred on the right on Home.

The card about something new on Home (`InsightsHomeCard`) takes the deep shades of the
habit's emoji (`EmojiColors.start` and `middle`; one habit only, for a connection the one
it is about, since two blended turn grey where they meet; blue without a colour), the same in light and dark, with white text and see-through white emoji
circles. It may stand on Home together with the streak card, the one exception to one loud
thing per screen. There is no X: opening it is what takes it away.

### Two habits together

`LinkedHabits` shows habits that go together: two overlapping circles with a link in the
accent colour between them. Where the pair isn't known, or is part of Plus, the emojis
shuffle (`ShufflingEmoji`, every 3 seconds, the sides in turn). With reduced motion the
first one stays, so it must never be the answer.

## Charts

- One message per chart, and the title or the value above it says the message.
- One accent. Compare by strength of the same colour or with grey, not with a second hue.
- Highlight one thing (today, this month), fade the rest.
- Grid lines at 0, 50 and 100 at most. Bars have round tops.
- Give the amount behind a percentage ("18 of 21 days") when it is small enough to matter.
- A smaller number than before is neutral grey text, not red. The one exception is the
  falling arrow next to a habit (**What changed** in the recap, **Slipping** in Insights).

## States

Every screen that shows data needs all of these designed:

- **Not enough data:** what will appear here, and what it takes. Show progress if it
  can be counted ("12 of 28 days").
- **Empty because the user was away:** say so without blame, never as 0 %.
- **Partial:** hide the parts that can't be trusted rather than showing weak numbers.
- **Locked (Plus):** see below.
- **Loading:** keep the layout and fade the content in. No spinners for local data.

### Locked (Plus) features

- Things that are free today stay free, and free things are never called premium.
- Show what the feature is with the user's own real headline, then what Plus adds. Never
  blur invented numbers.
- A locked screen (Insights, recap) is the unlocked layout with grey placeholder bars of
  fixed shapes, and one `LockedSheet` pinned to the bottom: title, one line, three features (or four, two by two),
  unlock (open padlock). No "Not now": the back button leaves. It is frosted glass with a slow blue and green glow and three habits
  linked on its top edge, and the page blurs more the closer it gets. This is the one
  exception to flat surfaces besides the nav bar and the round button.
- A card that opens something has a chevron; a locked placeholder opens nothing and has none.
- One lock per section, not one per row. The paywall opens only on a tap (and once at the end
  of onboarding). In a picker each locked choice carries a small lock instead, and what is in
  use is never locked.
- The story of a year asks a question instead ("?", **Get Plus to find out**), because a
  blurred emoji can be guessed. At most two such scenes, each with a plain **Next**.
- An offer that comes to the user counts as an ask: see [`support_asks.md`](support_asks.md).

## Motion

- Short and purposeful: 150 to 250 ms for state changes, 400 for layout, 650 for a
  number counting up. Curves `easeOut` / `easeOutCubic`.
- Content blurs and fades in, numbers count up, colours cross-fade in 200.
- Celebrate only when something was achieved, and never block the next tap.
- The story of a year (`YearStoryPage`) is the one exception to short: a film of up to eight
  scenes that only plays by itself once. The glow changes colour with the scene: blue and
  green, orange for the streak, warm yellow for perfect days, the emoji's colours for the habit of the year. See
  [`advanced_stats.md`](advanced_stats.md) § "The story of a year".
- Respect the reduced motion setting.

## Words

- Short, plain, warm. Talk to the user ("you"), like a friend who keeps notes.
- Say what the app knows and where it comes from ("Based on the last 6 months").
- Statistics describe, they don't explain: "On days with Walk, you complete Read more
  often", never "Walking makes you read".
- Habit names are the user's own text. Put them into a sentence unchanged, don't turn
  them into verbs.
- No blame, no exclamation marks outside celebrations, no jargon ("correlation").
- All text goes through ARB files. Assume 30 to 50 % longer translations.

## Checklist for a new screen

- [ ] Light and dark, and one non-green theme
- [ ] German and large text sizes fit, nothing important ends in an ellipsis
- [ ] Not enough data, empty, partial and locked states
- [ ] One primary button, one loud surface at most
- [ ] Colours from `cp`, existing widgets reused
- [ ] Touch targets of 44, meaning not carried by colour alone, reduced motion
