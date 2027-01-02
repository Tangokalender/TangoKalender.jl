# Submissions and review

Anyone with a (free) GitHub account can submit events; an editor reviews them before they appear. The site's
«Legg til arrangement» page explains the routes for submitters.

| Route | Form | For |
|:--|:--|:--|
| The form on the site | «Legg til arrangement» → «Skjema» (sent through «Nytt arrangement (JSON)»; corrections through «Rett opp arrangement (fra skjemaet på nettsiden)», label `rettelse`) | One event or a series, filled in on the site with a preview. See [The form on the site](@ref). |
| One event | «Nytt arrangement» | A single event, or a simple weekly series («Gjentas: Ukentlig»). |
| Spreadsheet | «Nytt arrangement (fra tabell)» | Many dates: row 1 the column names, row 2 what all rows share, the rest only what differs. |
| JSON | «Nytt arrangement (JSON)» | An AI assistant turns an event page into JSON, using the prompt on the site. |
| Correction | «Rett opp» on each event | Change or cancel one date, or all later dates in its series. Upcoming events open in the form on the site; past ones, and browsers that can't run the form, get the GitHub form (a blank field means unchanged; `-` clears). |

## The form on the site

`legg-til.html#skjema` has a form in Norwegian, English and Spanish. It checks the fields as they are typed, with the
same rules the editors' tools use, and shows the event as a card before anything is sent. «Send» opens the
«Nytt arrangement (JSON)» form on GitHub with the JSON filled in (or copies it when it is too long for a link), so
the submitter still needs a GitHub account and the bot and the review work as for the other routes.

- **Times** are typed as 24-hour text («20:30», «2030», «kl. 20»). Seconds from a spreadsheet's time cell
  («19:00:00») are dropped.
- **Price** is whole kroner; «Gratis» or «Free» is stored as 0.
- **Town** («Poststed») is filled in with the site's city and can be changed: venues just outside the city are
  allowed, and the editors decide what is too far away.
- **A venue used before** can be picked from a list, which fills in venue, address and town; a new venue is typed
  into those fields as before. The list is made when the site is built, from all events: spellings of one place
  (nearly the same name, the same house number, nearly the same street) are one entry, that of the newest event.
- **DJ** must be given for a new milonga; «TBA» is accepted and stored as written. The spreadsheet route
  asks for it too; the plain GitHub form does not.
- **Repeat** makes a weekly or monthly series, with dates to skip, and shows the dates.
- **An event of the calendar** can be fetched as the template of a new one, or to be corrected.
- **Corrections:** «Rett opp» on an upcoming event opens the form with the event filled in. The card marks what
  changes; the event can be cancelled, a comment added, and in a series the change can apply to this date or to this
  and all later dates. The form sends `{"correct": "<id>", "scope": "one" or "series", "comment": …, "changes": {…}}`
  with only the fields that changed (so the link stays short);
  the bot applies what differs from the stored event, by the rules of the correction form.

The link to GitHub carries the JSON, and GitHub refuses addresses longer than about 8 000 characters (the form stops
at 6 000, since letters such as «å» and spaces take several characters each in an address, and a login on the way
makes it longer). A description too long for that is reported in the form («Teksten er for lang …», with roughly how
much to cut) and can't be sent from it. Only a series with many dates goes over the limit some other way: its JSON
is copied, and the submitter pastes it into the empty GitHub form. A correction sends only the changed fields, so an
old event with a long text can still be corrected.

The form's code is fetched when someone starts to use it, so the other pages, and visitors who don't use it, load
nothing extra. It needs a browser from about 2024 or later; without one, the GitHub forms remain.

## What the intake bot does

When an issue with the label `nytt-arrangement` or `rettelse` is opened or edited, the *Intake* workflow:

1. reads the form and writes or changes the event files, checking the whole calendar;
   new dates of an existing series join it (see below);
2. looks up map positions for new addresses (`venues.json`);
3. opens a pull request on the branch `arrangement/issue-<number>` with a summary, and comments on the issue. The
   summary names the GitHub account that sent the form and shows the event as a card; several dates show the first
   card and a table of what differs, and a correction shows the card with what was added and removed.

If the form can't be read, the bot explains what's wrong in a comment and adds the label `trenger-retting`. When the
submitter edits the issue, the bot tries again. The AI form accepts a few field names that assistants tend to guess
(`price`, `flyer`, `image`, `url`, …) and renames them (`price_nok`, `flyer_url`, `link`); any other unknown field
is refused, and the comment lists the allowed ones.

## New dates of an existing series

A submitted event joins a series that is already in the calendar when it has the same title (or the same series id)
**and** the same organiser or venue name. It then gets that `series` and the id `<series>-YYYY-MM-DD`, so a single
new date of a regular milonga or practica shows up with its other dates. The bot's comment names the series
(«Legges til i den eksisterende serien …»). If a submitted date is already in the series, also under another id
with the same start time, the bot refuses it and points to «Rett opp». Same title but a different organiser and venue stays a separate event.

## Reviewing a bot pull request

- Read the summary in the pull request and the changed files. Check names against the source, the times and the
  venue.
- Pull requests opened by the bot don't start the *Validate* check (a GitHub rule), but the bot has already validated
  the whole calendar.
- Merge: the site is rebuilt within a few minutes. Merging also closes the issue.
- To change something first, push to the pull request's branch, or merge and fix it with
  [Bulk edits with tangoedit](@ref).
