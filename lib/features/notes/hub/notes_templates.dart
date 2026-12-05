/// Built-in note templates: 63 across 7 categories. Bodies are Markdown
/// with checklists; `{date}` is filled in when a note is made.
library;

abstract final class NoteTemplateCategory {
  static const daily = 'daily';
  static const planning = 'planning';
  static const system = 'system';
  static const wellbeing = 'wellbeing';
  static const study = 'study';
  static const creative = 'creative';
  static const lists = 'lists';
  static const custom = 'custom';
  static const all = [daily, planning, system, wellbeing, study, creative, lists];
}

class NoteTemplate {
  const NoteTemplate(this.id, this.category, this.title, this.icon, this.body);
  final String id;
  final String category;
  final String title;

  /// Key into the shared icon choices.
  final String icon;
  final String body;

  String fill(DateTime now) {
    final d = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return body.replaceAll('{date}', d);
  }
}

const noteTemplates = <NoteTemplate>[
  // ─────────────── Daily ───────────────
  NoteTemplate('daily-page', NoteTemplateCategory.daily, 'Daily page', 'calendar',
      '## {date}\n\n### Top three\n- [ ] \n- [ ] \n- [ ] \n\n### Notes\n\n\n### Grateful for\n- '),
  NoteTemplate('morning', NoteTemplateCategory.daily, 'Morning check-in', 'sun',
      '## Morning · {date}\n\n**How did we sleep?** \n\n**Who is around?** \n\n**One thing for today:** \n\n- [ ] Water\n- [ ] Meds\n- [ ] Food'),
  NoteTemplate('evening', NoteTemplateCategory.daily, 'Evening wind-down', 'moon',
      '## Evening · {date}\n\n**What went okay today?**\n\n**What was hard?**\n\n**Tomorrow, just one thing:**\n\n- [ ] Phone charging\n- [ ] Alarm set'),
  NoteTemplate('three-good', NoteTemplateCategory.daily, 'Three good things', 'star',
      '## Three good things · {date}\n\n1. \n2. \n3. '),
  NoteTemplate('day-log', NoteTemplateCategory.daily, 'Day log', 'clock',
      '## Log · {date}\n\n| Time | What happened |\n|---|---|\n|  |  |\n|  |  |'),
  NoteTemplate('quick-capture', NoteTemplateCategory.daily, 'Quick capture', 'lightning',
      '## Inbox · {date}\n\n- \n- \n- '),
  NoteTemplate('weekly-review', NoteTemplateCategory.daily, 'Weekly review', 'repeat',
      '## Week of {date}\n\n### Went well\n- \n\n### Didn\'t go to plan\n- \n\n### Carry over\n- [ ] \n\n### Next week\n- [ ] '),
  NoteTemplate('monthly-review', NoteTemplateCategory.daily, 'Monthly review', 'chart',
      '## Month review · {date}\n\n### Highlights\n- \n\n### Lessons\n- \n\n### Focus for next month\n- '),
  NoteTemplate('done-list', NoteTemplateCategory.daily, 'Done list', 'check',
      '## Done today · {date}\n\nEverything counts.\n\n- [x] '),

  // ─────────────── Planning ───────────────
  NoteTemplate('project', NoteTemplateCategory.planning, 'Project plan', 'flag',
      '## Project\n\n**Goal:** \n**Why it matters:** \n**Due:** \n\n### Steps\n- [ ] \n- [ ] \n- [ ] \n\n### Notes\n'),
  NoteTemplate('meeting', NoteTemplateCategory.planning, 'Meeting notes', 'users',
      '## Meeting · {date}\n\n**With:** \n**About:** \n\n### Notes\n- \n\n### Decisions\n- \n\n### Follow-ups\n- [ ] '),
  NoteTemplate('goal', NoteTemplateCategory.planning, 'Goal', 'target',
      '## Goal\n\n**What:** \n**By when:** \n**How we\'ll know:** \n\n### Small steps\n- [ ] \n- [ ] \n\n### What might get in the way\n- '),
  NoteTemplate('trip', NoteTemplateCategory.planning, 'Trip planner', 'airplane',
      '## Trip\n\n**Where:** \n**When:** \n\n### Bookings\n- [ ] Travel\n- [ ] Stay\n\n### Packing\n- [ ] Charger\n- [ ] Meds\n- [ ] ID\n\n### Plans\n- '),
  NoteTemplate('event-plan', NoteTemplateCategory.planning, 'Event planner', 'gift',
      '## Event\n\n**Date:** \n**Place:** \n**Guests:** \n\n### To do\n- [ ] Invite\n- [ ] Food\n- [ ] Supplies\n\n### Budget\n- '),
  NoteTemplate('decision', NoteTemplateCategory.planning, 'Decision helper', 'scales',
      '## Decision\n\n**Question:** \n\n### Option A\nPros:\n- \nCons:\n- \n\n### Option B\nPros:\n- \nCons:\n- \n\n**What we chose and why:** '),
  NoteTemplate('appointment', NoteTemplateCategory.planning, 'Appointment prep', 'calendar',
      '## Appointment · {date}\n\n**With:** \n\n### Questions to ask\n- \n\n### Things to mention\n- \n\n### What they said\n- '),
  NoteTemplate('budget-plan', NoteTemplateCategory.planning, 'Spending plan', 'wallet',
      '## Spending plan\n\n| Item | Planned | Actual |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('routine', NoteTemplateCategory.planning, 'Routine builder', 'repeat',
      '## Routine\n\n**When:** \n\n- [ ] \n- [ ] \n- [ ] \n\n**What helps:** '),

  // ─────────────── System ───────────────
  NoteTemplate('front-log', NoteTemplateCategory.system, 'Switch notes', 'swap',
      '## Switch notes · {date}\n\n**Who was around:** \n**What was happening:** \n**Anything to pass on:** '),
  NoteTemplate('handoff', NoteTemplateCategory.system, 'Handoff note', 'handshake',
      '## Handoff · {date}\n\n### What I did\n- \n\n### Still to do\n- [ ] \n\n### Good to know\n- '),
  NoteTemplate('system-meeting', NoteTemplateCategory.system, 'System meeting', 'chat',
      '## System meeting · {date}\n\n**Who joined:** \n\n### Topics\n- \n\n### Agreed\n- \n\n### Follow-ups\n- [ ] '),
  NoteTemplate('intro', NoteTemplateCategory.system, 'Introduction', 'user',
      '## About me\n\n**Name:** \n**Pronouns:** \n**Likes:** \n**Dislikes:** \n**Comforts:** \n\n### How to help me\n- '),
  NoteTemplate('agreements', NoteTemplateCategory.system, 'System agreements', 'scroll',
      '## Agreements\n\n1. \n2. \n3. \n\n_Last talked about {date}_'),
  NoteTemplate('message-board', NoteTemplateCategory.system, 'Message board', 'pin',
      '## Message board\n\n- **To everyone:** \n- **To:** '),
  NoteTemplate('safe-plan', NoteTemplateCategory.system, 'Grounding plan', 'anchor',
      '## Grounding plan\n\n### Things that help\n- \n\n### People to reach\n- \n\n### Safe places\n- '),
  NoteTemplate('inner-world', NoteTemplateCategory.system, 'Inner world notes', 'house',
      '## Inner world\n\n### Places\n- \n\n### Who lives where\n- \n\n### Changes noticed\n- '),
  NoteTemplate('memory-gap', NoteTemplateCategory.system, 'Catch-up note', 'question',
      '## Catching up · {date}\n\n**Last thing I remember:** \n**What I found:** \n**Questions for others:** \n- '),

  // ─────────────── Wellbeing ───────────────
  NoteTemplate('feelings', NoteTemplateCategory.wellbeing, 'Feelings check', 'heart',
      '## Feelings · {date}\n\n**Right now I feel:** \n**In my body:** \n**What I need:** '),
  NoteTemplate('symptoms', NoteTemplateCategory.wellbeing, 'Symptom notes', 'pill',
      '## Symptoms · {date}\n\n| Time | What | How strong (1–10) |\n|---|---|---|\n|  |  |  |\n\n**Helped:** '),
  NoteTemplate('meds', NoteTemplateCategory.wellbeing, 'Medication list', 'pill',
      '## Medications\n\n| Name | Dose | When |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('therapy', NoteTemplateCategory.wellbeing, 'Therapy notes', 'chat',
      '## Session · {date}\n\n### Talked about\n- \n\n### Takeaways\n- \n\n### To try before next time\n- [ ] '),
  NoteTemplate('self-care', NoteTemplateCategory.wellbeing, 'Self-care menu', 'leaf',
      '## Self-care menu\n\n### 5 minutes\n- \n\n### 30 minutes\n- \n\n### A whole afternoon\n- '),
  NoteTemplate('sleep-diary', NoteTemplateCategory.wellbeing, 'Sleep diary', 'moon',
      '## Sleep · {date}\n\n**Bed:** \n**Woke:** \n**Woke up during the night:** \n**Rested? (1–5):** '),
  NoteTemplate('trigger', NoteTemplateCategory.wellbeing, 'Hard moment notes', 'shield',
      '## Hard moment · {date}\n\n**What happened before:** \n**What I noticed:** \n**What helped:** \n**Next time I can try:** '),
  NoteTemplate('food', NoteTemplateCategory.wellbeing, 'Meal ideas', 'fork',
      '## Easy meals\n\n- [ ] \n- [ ] \n- [ ] \n\n### Safe snacks\n- '),
  NoteTemplate('movement', NoteTemplateCategory.wellbeing, 'Movement log', 'barbell',
      '## Movement · {date}\n\n**What:** \n**How long:** \n**How it felt:** '),

  // ─────────────── School & work ───────────────
  NoteTemplate('lecture', NoteTemplateCategory.study, 'Class notes', 'graduation',
      '## Class · {date}\n\n**Subject:** \n\n### Key points\n- \n\n### Questions\n- \n\n### Homework\n- [ ] '),
  NoteTemplate('cornell', NoteTemplateCategory.study, 'Cornell notes', 'book',
      '## Topic\n\n| Cues | Notes |\n|---|---|\n|  |  |\n\n### Summary\n'),
  NoteTemplate('study-plan', NoteTemplateCategory.study, 'Study plan', 'target',
      '## Study plan\n\n**Exam / due:** \n\n- [ ] Topic 1\n- [ ] Topic 2\n- [ ] Practice questions\n- [ ] Review'),
  NoteTemplate('essay', NoteTemplateCategory.study, 'Essay outline', 'pen',
      '## Essay\n\n**Question:** \n**Main argument:** \n\n### Points\n1. \n2. \n3. \n\n### Sources\n- '),
  NoteTemplate('flashcards', NoteTemplateCategory.study, 'Term list', 'cards',
      '## Terms\n\n- **Term** — meaning\n- **Term** — meaning'),
  NoteTemplate('work-day', NoteTemplateCategory.study, 'Work day', 'briefcase',
      '## Work · {date}\n\n### Priorities\n- [ ] \n- [ ] \n\n### Waiting on\n- \n\n### Notes\n'),
  NoteTemplate('one-on-one', NoteTemplateCategory.study, 'One-to-one', 'users',
      '## 1:1 · {date}\n\n### My updates\n- \n\n### Questions\n- \n\n### Actions\n- [ ] '),
  NoteTemplate('bug-report', NoteTemplateCategory.study, 'Problem report', 'wrench',
      '## Problem\n\n**What happened:** \n**What I expected:** \n**Steps:**\n1. \n2. \n\n**Notes:** '),
  NoteTemplate('reading', NoteTemplateCategory.study, 'Reading notes', 'book',
      '## Reading\n\n**Title:** \n**Author:** \n\n### Ideas\n- \n\n### Quotes\n> \n\n### What I think\n'),

  // ─────────────── Creative ───────────────
  NoteTemplate('story', NoteTemplateCategory.creative, 'Story idea', 'pen',
      '## Story idea\n\n**Premise:** \n**Characters:** \n**Setting:** \n**Conflict:** \n\n### Scenes\n- '),
  NoteTemplate('character', NoteTemplateCategory.creative, 'Character sheet', 'mask',
      '## Character\n\n**Name:** \n**Look:** \n**Wants:** \n**Fears:** \n**Voice:** '),
  NoteTemplate('worldbuilding', NoteTemplateCategory.creative, 'World notes', 'globe',
      '## World\n\n### Places\n- \n\n### History\n- \n\n### Rules\n- '),
  NoteTemplate('poem', NoteTemplateCategory.creative, 'Poem draft', 'feather',
      '## Untitled\n\n\n\n_{date}_'),
  NoteTemplate('song', NoteTemplateCategory.creative, 'Song lyrics', 'music',
      '## Song\n\n**Verse 1**\n\n\n**Chorus**\n\n\n**Verse 2**\n'),
  NoteTemplate('art-ideas', NoteTemplateCategory.creative, 'Art ideas', 'palette',
      '## Art ideas\n\n- [ ] \n- [ ] \n\n### Colours\n- \n\n### References\n- '),
  NoteTemplate('dream', NoteTemplateCategory.creative, 'Dream notes', 'cloud',
      '## Dream · {date}\n\n**What happened:** \n**Who was there:** \n**How it felt:** '),
  NoteTemplate('mood-board', NoteTemplateCategory.creative, 'Mood board', 'image',
      '## Mood board\n\nAdd pictures here.\n\n**Feeling:** \n**Words:** '),
  NoteTemplate('brainstorm', NoteTemplateCategory.creative, 'Brainstorm', 'lightbulb',
      '## Brainstorm · {date}\n\n**Topic:** \n\n- \n- \n- \n- \n\n### Best ones\n- '),

  // ─────────────── Lists ───────────────
  NoteTemplate('todo', NoteTemplateCategory.lists, 'To-do list', 'check',
      '## To do\n\n- [ ] \n- [ ] \n- [ ] '),
  NoteTemplate('shopping', NoteTemplateCategory.lists, 'Shopping list', 'cart',
      '## Shopping\n\n### Food\n- [ ] \n\n### Home\n- [ ] \n\n### Other\n- [ ] '),
  NoteTemplate('packing', NoteTemplateCategory.lists, 'Packing list', 'bag',
      '## Packing\n\n- [ ] Clothes\n- [ ] Toiletries\n- [ ] Charger\n- [ ] Meds\n- [ ] Comfort item'),
  NoteTemplate('watch', NoteTemplateCategory.lists, 'Watch list', 'film',
      '## To watch\n\n- [ ] \n- [ ] \n\n### Watched\n- [x] '),
  NoteTemplate('books', NoteTemplateCategory.lists, 'Reading list', 'book',
      '## To read\n\n- [ ] \n- [ ] \n\n### Finished\n- [x] '),
  NoteTemplate('gifts', NoteTemplateCategory.lists, 'Gift ideas', 'gift',
      '## Gift ideas\n\n| For | Idea | Got it |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('chores', NoteTemplateCategory.lists, 'Chore list', 'broom',
      '## Chores\n\n### Daily\n- [ ] \n\n### Weekly\n- [ ] \n\n### Monthly\n- [ ] '),
  NoteTemplate('contacts-list', NoteTemplateCategory.lists, 'Useful numbers', 'phone',
      '## Useful numbers\n\n| Who | Number | Notes |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('bucket', NoteTemplateCategory.lists, 'Someday list', 'star',
      '## Someday\n\n- [ ] \n- [ ] \n- [ ] '),
];
