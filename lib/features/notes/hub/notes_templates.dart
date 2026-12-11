/// Built-in note templates: 60 across 6 categories. Bodies are Markdown in
/// the editor's block format (headings, checklists, tables, callouts,
/// collapsible sections); `{date}` is filled in when a note is made.
library;

abstract final class NoteTemplateCategory {
  static const school = 'school';
  static const personal = 'personal';
  static const creative = 'creative';
  static const system = 'system';
  static const work = 'work';
  static const lifestyle = 'lifestyle';
  static const custom = 'custom';
  static const all = [school, personal, creative, system, work, lifestyle];

  static String label(String c, {bool es = false}) => switch (c) {
    school => es ? 'Escuela y estudio' : 'School & education',
    personal => es ? 'Organización personal' : 'Personal organization',
    creative => es ? 'Escritura creativa' : 'Creative writing',
    system => es ? 'Sistema y headmates' : 'System & headmates',
    work => es ? 'Proyectos y trabajo' : 'Projects & work',
    lifestyle => es ? 'Colecciones y estilo de vida' : 'Collections & lifestyle',
    _ => es ? 'Mis plantillas' : 'My templates',
  };
}

class NoteTemplate {
  const NoteTemplate(this.id, this.category, this.title, this.icon, this.body, {this.type = 'standard', this.description = ''});
  final String id;
  final String category;
  final String title;

  /// Key into the shared icon choices.
  final String icon;
  final String body;

  /// Note type the template creates.
  final String type;
  final String description;

  String fill(DateTime now) {
    final d = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return body.replaceAll('{date}', d);
  }
}

const noteTemplates = <NoteTemplate>[
  // ─────────────── School & education ───────────────
  NoteTemplate('class-lecture', NoteTemplateCategory.school, 'Class lecture notes', 'graduation', type: 'class',
      description: 'Key points, examples and homework from one lecture',
      '## Lecture · {date}\n\n**Course:** \n**Topic:** \n**Lecturer:** \n\n### Key points\n- \n- \n\n### Examples worked in class\n1. \n\n> [!question] Things I didn\'t follow\n> \n\n### Homework\n- [ ] \n\n### One-line summary\n'),
  NoteTemplate('cornell', NoteTemplateCategory.school, 'Cornell notes', 'book', type: 'study',
      description: 'Cue column, notes column and summary',
      '## Topic\n\n**Date:** {date}\n\n| Cues & questions | Notes |\n|---|---|\n|  |  |\n|  |  |\n|  |  |\n\n### Summary\nIn my own words:\n'),
  NoteTemplate('study-guide', NoteTemplateCategory.school, 'Study guide', 'brain', type: 'study',
      description: 'Concepts, definitions and practice questions',
      '## Study guide: \n\n### Big ideas\n1. \n2. \n3. \n\n### Definitions\n| Term | Meaning |\n|---|---|\n|  |  |\n\n### Formulas & rules\n```\n\n```\n\n<details><summary>Practice questions (open when ready)</summary>\n\n1. \n2. \n\n</details>\n\n### I still need to review\n- [ ] '),
  NoteTemplate('exam-prep', NoteTemplateCategory.school, 'Exam preparation', 'target', type: 'study',
      description: 'Countdown plan with topics and confidence',
      '## Exam: \n\n**Date:** \n**Format:** \n**Allowed materials:** \n\n### Topics and confidence\n| Topic | Confidence (1–5) | Revised? |\n|---|---|---|\n|  |  |  |\n\n### Revision plan\n- [ ] One week out: \n- [ ] Three days out: \n- [ ] Day before: light review only\n\n> [!tip] Exam morning\n> Water, food, ID, pens, arrive early.'),
  NoteTemplate('assignment', NoteTemplateCategory.school, 'Assignment planner', 'check', type: 'project',
      description: 'Break an assignment into dated steps',
      '## Assignment: \n\n**Class:** \n**Due:** \n**Worth:** %\n\n### Brief in my own words\n\n### Steps\n- [ ] Read the brief and rubric\n- [ ] Research\n- [ ] Outline\n- [ ] First draft\n- [ ] Edit\n- [ ] Check references\n- [ ] Submit\n\n### Questions for the teacher\n- '),
  NoteTemplate('research-outline', NoteTemplateCategory.school, 'Research outline', 'globe', type: 'research',
      description: 'Question, thesis, sections and sources',
      '## Research question\n\n\n### Thesis\n\n### Outline\n1. Introduction\n2. \n   - \n3. \n   - \n4. Conclusion\n\n### Sources\n| Source | Key point | Page |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('vocabulary', NoteTemplateCategory.school, 'Vocabulary sheet', 'chat', type: 'reference',
      description: 'Words, meanings and example sentences',
      '## Vocabulary · \n\n| Word | Meaning | Example sentence |\n|---|---|---|\n|  |  |  |\n|  |  |  |\n|  |  |  |\n\n### Words I keep mixing up\n- '),
  NoteTemplate('lab-report', NoteTemplateCategory.school, 'Lab report', 'drop', type: 'research',
      description: 'Aim, method, results and analysis',
      '## Lab report: \n\n**Date:** {date}\n**Partners:** \n\n### Aim\n\n### Hypothesis\n\n### Materials\n- \n\n### Method\n1. \n2. \n\n### Results\n| Trial | Measurement | Notes |\n|---|---|---|\n| 1 |  |  |\n| 2 |  |  |\n\n### Analysis\n\n### Conclusion\n\n> [!warning] Safety notes\n> '),
  NoteTemplate('reading-notes', NoteTemplateCategory.school, 'Reading notes', 'book', type: 'study',
      description: 'Chapter by chapter with quotes',
      '## Reading: \n\n**Author:** \n**Chapters:** \n\n### Main argument\n\n### Notes by chapter\n<details><summary>Chapter 1</summary>\n\n- \n\n</details>\n\n### Quotes worth keeping\n> \n\n### My response\n'),
  NoteTemplate('semester', NoteTemplateCategory.school, 'Semester planner', 'clock', type: 'table',
      description: 'Classes, key dates and goals for the term',
      '## Semester plan\n\n### Classes\n| Class | Day / time | Room | Teacher |\n|---|---|---|---|\n|  |  |  |  |\n\n### Key dates\n| Date | What |\n|---|---|\n|  |  |\n\n### Goals this term\n- [ ] \n- [ ] '),

  // ─────────────── Personal organization ───────────────
  NoteTemplate('daily-checklist', NoteTemplateCategory.personal, 'Daily checklist', 'sun', type: 'checklist',
      description: 'Basics, today\'s three and a done list',
      '## {date}\n\n### Basics\n- [ ] Water\n- [ ] Food\n- [ ] Meds\n- [ ] Some movement\n\n### Today\'s three\n- [ ] \n- [ ] \n- [ ] \n\n### If there\'s time\n- [ ] '),
  NoteTemplate('weekly-planner', NoteTemplateCategory.personal, 'Weekly planner', 'repeat', type: 'table',
      description: 'A day-by-day grid for the week',
      '## Week of {date}\n\n| Day | Plans | Must do |\n|---|---|---|\n| Mon |  |  |\n| Tue |  |  |\n| Wed |  |  |\n| Thu |  |  |\n| Fri |  |  |\n| Sat |  |  |\n| Sun |  |  |\n\n### Focus this week\n- [ ] '),
  NoteTemplate('monthly-goals', NoteTemplateCategory.personal, 'Monthly goals', 'star', type: 'project',
      description: 'Goals, small steps and a month-end review',
      '## Goals for this month\n\n### Goals\n1. \n2. \n3. \n\n### Small steps\n- [ ] \n- [ ] \n\n<details><summary>End of month review</summary>\n\n**What went well:** \n**What to change:** \n\n</details>'),
  NoteTemplate('shopping-list', NoteTemplateCategory.personal, 'Shopping list', 'cart', type: 'shopping',
      description: 'Grouped by aisle',
      '## Shopping\n\n### Fruit & veg\n- [ ] \n\n### Fridge\n- [ ] \n\n### Cupboard\n- [ ] \n\n### Household\n- [ ] '),
  NoteTemplate('packing-list', NoteTemplateCategory.personal, 'Packing list', 'bag', type: 'checklist',
      description: 'Essentials, clothes and comfort items',
      '## Packing for \n\n### Essentials\n- [ ] ID\n- [ ] Phone & charger\n- [ ] Meds\n- [ ] Keys\n\n### Clothes\n- [ ] \n\n### Toiletries\n- [ ] \n\n### Comfort items\n- [ ] '),
  NoteTemplate('meal-ideas', NoteTemplateCategory.personal, 'Meal ideas', 'bowl', type: 'table',
      description: 'Easy meals sorted by effort',
      '## Meal ideas\n\n| Meal | Effort | Have ingredients? |\n|---|---|---|\n|  | Low |  |\n|  | Medium |  |\n\n### Zero-effort backups\n- \n\n### Want to try\n- '),
  NoteTemplate('household', NoteTemplateCategory.personal, 'Household tasks', 'house', type: 'checklist',
      description: 'Daily, weekly and monthly chores',
      '## Household\n\n### Daily\n- [ ] Dishes\n- [ ] Tidy one surface\n\n### Weekly\n- [ ] Laundry\n- [ ] Bins\n- [ ] Change bedding\n\n### Monthly\n- [ ] \n\n> [!tip] Split it up\n> Assign tasks to whoever is around using the checklist assignee.'),
  NoteTemplate('appointment-prep', NoteTemplateCategory.personal, 'Appointment preparation', 'pill', type: 'checklist',
      description: 'Questions, symptoms and what to bring',
      '## Appointment · {date}\n\n**With:** \n**Where:** \n**Time:** \n\n### Bring\n- [ ] ID / card\n- [ ] List of meds\n\n### What I want to mention\n- \n\n### Questions\n- \n\n### What they said\n'),
  NoteTemplate('gift-ideas', NoteTemplateCategory.personal, 'Gift ideas', 'gift', type: 'table',
      description: 'People, ideas, budget and bought',
      '## Gift ideas\n\n| For | Idea | Budget | Bought |\n|---|---|---|---|\n|  |  |  |  |\n\n### Dates to remember\n- '),
  NoteTemplate('wish-list', NoteTemplateCategory.personal, 'Wish list', 'sparkle', type: 'checklist',
      description: 'Things we\'d like, with links and prices',
      '## Wish list\n\n| Item | Link | Price | Priority |\n|---|---|---|---|\n|  |  |  |  |\n\n### Got it\n- [x] '),

  // ─────────────── Creative writing ───────────────
  NoteTemplate('character-profile', NoteTemplateCategory.creative, 'Character profile', 'ghost', type: 'character',
      description: 'Look, personality, history and voice',
      '## Character name\n\n**Role in story:** \n**Age:** \n**Pronouns:** \n\n### Appearance\n\n### Personality\n- Strengths: \n- Flaws: \n\n### Backstory\n\n### Wants vs needs\n**Wants:** \n**Needs:** \n\n### Voice\n> A line they would say:'),
  NoteTemplate('worldbuilding', NoteTemplateCategory.creative, 'Worldbuilding', 'mountain', type: 'creative',
      description: 'Geography, cultures, magic and history',
      '## World: \n\n### Geography\n\n### Cultures & peoples\n| Group | Values | Where |\n|---|---|---|\n|  |  |  |\n\n### Rules (magic / technology)\n> [!important] Hard limits\n> \n\n### History\n- '),
  NoteTemplate('story-outline', NoteTemplateCategory.creative, 'Story outline', 'pin', type: 'creative',
      description: 'Three acts with turning points',
      '## Story: \n\n**Logline:** \n\n### Act one\n- Opening image: \n- Inciting incident: \n\n### Act two\n- Rising stakes: \n- Midpoint: \n- Low point: \n\n### Act three\n- Climax: \n- Resolution: '),
  NoteTemplate('chapter-planner', NoteTemplateCategory.creative, 'Chapter planner', 'book', type: 'table',
      description: 'Chapter goals, POV and status',
      '## Chapters\n\n| # | Title | POV | Goal | Status |\n|---|---|---|---|---|\n| 1 |  |  |  | Idea |\n| 2 |  |  |  | Idea |\n| 3 |  |  |  | Idea |'),
  NoteTemplate('scene-planner', NoteTemplateCategory.creative, 'Scene planner', 'film', type: 'creative',
      description: 'Goal, conflict and outcome for one scene',
      '## Scene: \n\n**Where:** \n**When:** \n**Who\'s there:** \n\n### Goal\n\n### Conflict\n\n### Outcome\n\n### Sensory details\n- Sight: \n- Sound: \n- Smell: '),
  NoteTemplate('relationships-map', NoteTemplateCategory.creative, 'Character relationships', 'heart', type: 'table',
      description: 'Who is what to whom',
      '## Character relationships\n\n| Character | Character | Relationship | Tension |\n|---|---|---|---|\n|  |  |  |  |\n\n### How these change over the story\n- '),
  NoteTemplate('dialogue', NoteTemplateCategory.creative, 'Dialogue ideas', 'chat', type: 'creative',
      description: 'Lines, exchanges and voice notes',
      '## Dialogue ideas\n\n### Lines I like\n> \n\n### Exchanges\n**A:** \n**B:** \n\n### Voice notes per character\n- '),
  NoteTemplate('lore', NoteTemplateCategory.creative, 'Lore encyclopedia', 'castle', type: 'reference',
      description: 'Entries you can collapse and link',
      '## Lore\n\nLink entries with [[Entry name]].\n\n<details><summary>Entry: </summary>\n\n**Type:** place / person / object / event\n\n\n</details>\n\n<details><summary>Entry: </summary>\n\n\n</details>'),
  NoteTemplate('writing-prompts', NoteTemplateCategory.creative, 'Writing prompts', 'bulb', type: 'creative',
      description: 'Prompts to try and what came of them',
      '## Writing prompts\n\n- [ ] Someone finds a letter addressed to them, dated tomorrow.\n- [ ] A town where it has never rained.\n- [ ] Two characters stuck in a lift.\n- [ ] \n\n### What I wrote\n'),
  NoteTemplate('creative-brainstorm', NoteTemplateCategory.creative, 'Creative brainstorming', 'lightning', type: 'brainstorm',
      description: 'Free ideas, then sort the good ones',
      '## Brainstorm: \n\n> [!tip] Rules\n> Quantity over quality. No judging yet.\n\n- \n- \n- \n- \n- \n\n### Keep\n- \n\n### Maybe later\n- '),

  // ─────────────── System & headmate organization ───────────────
  NoteTemplate('system-meeting', NoteTemplateCategory.system, 'System meeting', 'users', type: 'meeting',
      description: 'Agenda, voices heard, agreements',
      '## System meeting · {date}\n\n**Facilitator:** \n**Present:** \n\n### Agenda\n1. \n2. \n\n### What was said\n- \n\n### Agreements\n- \n\n### Follow-ups\n- [ ] '),
  NoteTemplate('headmate-intro', NoteTemplateCategory.system, 'Headmate introduction', 'sparkle', type: 'communication',
      description: 'A friendly hello to the rest of the system',
      '## Hi, I\'m \n\n**Pronouns:** \n**I usually show up when:** \n\n### Things I like\n- \n\n### Things that are hard for me\n- \n\n### How to help me\n- \n\n### How I can help others\n- '),
  NoteTemplate('shared-responsibilities', NoteTemplateCategory.system, 'Shared responsibilities', 'key', type: 'table',
      description: 'Who handles what',
      '## Shared responsibilities\n\n| Task | Who usually | Backup | Notes |\n|---|---|---|---|\n| Meds |  |  |  |\n| Bills |  |  |  |\n| Work / school |  |  |  |\n| Food |  |  |  |'),
  NoteTemplate('internal-communication', NoteTemplateCategory.system, 'Internal communication', 'chat', type: 'communication',
      description: 'A message thread between headmates',
      '**To:** \n**From:** \n**Date:** {date}\n\n### Message\n\n\n### Replies\n- '),
  NoteTemplate('system-announcement', NoteTemplateCategory.system, 'System announcements', 'warning', type: 'announcement',
      description: 'Something everyone should know',
      '> [!important] Announcement · {date}\n> \n\n**From:** \n**Applies to:** everyone\n\n### Details\n\n### Please acknowledge\n- [ ] '),
  NoteTemplate('handover', NoteTemplateCategory.system, 'Handover notes', 'repeat', type: 'communication',
      description: 'What the next fronter needs to know',
      '## Handover · {date}\n\n### What I did\n- \n\n### Still to do\n- [ ] \n\n### Where things are\n- \n\n> [!warning] Heads up\n> '),
  NoteTemplate('shared-agreements', NoteTemplateCategory.system, 'Shared agreements', 'shield', type: 'reference',
      description: 'Rules everyone signed up to',
      '## Our agreements\n\n1. \n2. \n3. \n\n### Agreed by\n- [ ] \n\n_Last reviewed {date}_'),
  NoteTemplate('headspace', NoteTemplateCategory.system, 'Headspace ideas', 'tree', type: 'creative',
      description: 'Places, changes and wishes for the inner world',
      '## Headspace\n\n### Places\n| Place | Who uses it | Feel |\n|---|---|---|\n|  |  |  |\n\n### Ideas to add\n- [ ] \n\n### Changes noticed\n- '),
  NoteTemplate('welcome', NoteTemplateCategory.system, 'Welcome notes', 'door', type: 'communication',
      description: 'For a new or returning headmate',
      '## Welcome!\n\nYou\'re safe, and you\'re not alone.\n\n### Right now\n- **Date:** {date}\n- **Where we live:** \n- **Who to ask:** \n\n### Things to know\n- \n\n> [!tip] Take your time\n> Nobody expects you to know everything yet.'),
  NoteTemplate('system-project', NoteTemplateCategory.system, 'System projects', 'crown', type: 'project',
      description: 'A shared project with owners',
      '## Project: \n\n**Why:** \n**Owners:** \n\n### Steps\n- [ ] \n- [ ] \n\n### Updates\n- {date}: started'),

  // ─────────────── Projects & work ───────────────
  NoteTemplate('project-overview', NoteTemplateCategory.work, 'Project overview', 'briefcase', type: 'project',
      description: 'Goal, scope, people and timeline',
      '## Project: \n\n**Goal:** \n**Owner:** \n**Due:** \n\n### In scope\n- \n\n### Out of scope\n- \n\n### Timeline\n| Milestone | Date | Status |\n|---|---|---|\n|  |  |  |\n\n### Risks\n- '),
  NoteTemplate('task-breakdown', NoteTemplateCategory.work, 'Task breakdown', 'check', type: 'checklist',
      description: 'Nested tasks with estimates',
      '## Task: \n\n- [ ] Phase 1\n  - [ ] \n  - [ ] \n- [ ] Phase 2\n  - [ ] \n- [ ] Phase 3\n  - [ ] \n\n**Estimate:** '),
  NoteTemplate('feature-planning', NoteTemplateCategory.work, 'Feature planning', 'bulb', type: 'project',
      description: 'Problem, users, requirements',
      '## Feature: \n\n### Problem\n\n### Who it\'s for\n\n### Requirements\n- [ ] Must: \n- [ ] Should: \n- [ ] Could: \n\n### Open questions\n- \n\n### Success looks like\n'),
  NoteTemplate('bug-report', NoteTemplateCategory.work, 'Bug report', 'wrench', type: 'reference',
      description: 'Steps, expected vs actual',
      '## Bug: \n\n**Version:** \n**Device:** \n\n### Steps to reproduce\n1. \n2. \n3. \n\n### Expected\n\n### Actual\n\n### Logs\n```\n\n```'),
  NoteTemplate('meeting-minutes', NoteTemplateCategory.work, 'Meeting minutes', 'clock', type: 'meeting',
      description: 'Attendees, decisions, action items',
      '## Meeting minutes · {date}\n\n**Attendees:** \n**Apologies:** \n\n### Agenda\n1. \n\n### Discussion\n- \n\n### Decisions\n- \n\n### Action items\n| Action | Owner | Due |\n|---|---|---|\n|  |  |  |'),
  NoteTemplate('design-brief', NoteTemplateCategory.work, 'Design brief', 'paint', type: 'project',
      description: 'Audience, tone, deliverables',
      '## Design brief\n\n**Client / for:** \n**Deadline:** \n\n### Audience\n\n### Tone & feel\n\n### Deliverables\n- [ ] \n\n### References\n- \n\n### Constraints\n- '),
  NoteTemplate('work-notes', NoteTemplateCategory.work, 'Work notes', 'coffee', type: 'standard',
      description: 'A running log for the workday',
      '## Work · {date}\n\n### Priorities\n- [ ] \n- [ ] \n\n### Notes\n- \n\n### Waiting on\n- \n\n### Tomorrow\n- '),
  NoteTemplate('event-planning', NoteTemplateCategory.work, 'Event planning', 'ticket', type: 'project',
      description: 'Venue, guests, budget, schedule',
      '## Event: \n\n**Date:** \n**Venue:** \n**Budget:** \n\n### Guests\n- \n\n### Schedule\n| Time | What |\n|---|---|\n|  |  |\n\n### To do\n- [ ] Invites\n- [ ] Food\n- [ ] Supplies'),
  NoteTemplate('progress-log', NoteTemplateCategory.work, 'Progress log', 'chart', type: 'table',
      description: 'Dated entries of what moved',
      '## Progress log\n\n| Date | Done | Next | Blockers |\n|---|---|---|---|\n| {date} |  |  |  |'),
  NoteTemplate('decision-log', NoteTemplateCategory.work, 'Decision log', 'question', type: 'reference',
      description: 'Decisions, options and reasons',
      '## Decision log\n\n### Decision: \n**Date:** {date}\n**Options considered:**\n1. \n2. \n\n**Chosen:** \n**Why:** \n**Revisit on:** '),

  // ─────────────── Collections & lifestyle ───────────────
  NoteTemplate('recipe-card', NoteTemplateCategory.lifestyle, 'Recipe card', 'fork', type: 'recipe',
      description: 'Ingredients you can tick off as you cook',
      '## Recipe: \n\n**Serves:** \n**Prep:** \n**Cook:** \n\n### Ingredients\n- [ ] \n- [ ] \n\n### Method\n1. \n2. \n\n> [!tip] Notes\n> '),
  NoteTemplate('book-review', NoteTemplateCategory.lifestyle, 'Book review', 'book', type: 'media',
      description: 'Rating, themes, favourite quotes',
      '## Book: \n\n**Author:** \n**Finished:** {date}\n**Rating:** ★★★★☆\n\n### In one sentence\n\n### What I loved\n\n### What I didn\'t\n\n### Quotes\n> '),
  NoteTemplate('movie-review', NoteTemplateCategory.lifestyle, 'Movie review', 'film', type: 'media',
      description: 'Watched with, rating, thoughts',
      '## Movie: \n\n**Watched:** {date}\n**With:** \n**Rating:** /10\n\n### Thoughts\n\n### Best scene\n\n### Would rewatch?\n'),
  NoteTemplate('music-recs', NoteTemplateCategory.lifestyle, 'Music recommendations', 'music', type: 'table',
      description: 'Songs and albums to share',
      '## Music\n\n| Song / album | Artist | From | Mood |\n|---|---|---|---|\n|  |  |  |  |\n\n### To listen to\n- [ ] '),
  NoteTemplate('game-notes', NoteTemplateCategory.lifestyle, 'Game notes', 'game', type: 'media',
      description: 'Progress, tips and secrets',
      '## Game: \n\n**Platform:** \n**Progress:** \n\n### Where I left off\n\n### Tips\n- \n\n<details><summary>Spoilers</summary>\n\n\n</details>\n\n### Goals\n- [ ] '),
  NoteTemplate('hobby-tracker', NoteTemplateCategory.lifestyle, 'Hobby tracker', 'paint', type: 'table',
      description: 'Sessions, time and what you made',
      '## Hobby: \n\n| Date | Time spent | What I did | Feeling |\n|---|---|---|---|\n| {date} |  |  |  |\n\n### Skills to learn\n- [ ] '),
  NoteTemplate('travel-ideas', NoteTemplateCategory.lifestyle, 'Travel ideas', 'airplane', type: 'checklist',
      description: 'Places, budget, best season',
      '## Travel ideas\n\n| Place | Why | Budget | Best time |\n|---|---|---|---|\n|  |  |  |  |\n\n### Next trip checklist\n- [ ] Dates\n- [ ] Travel\n- [ ] Stay'),
  NoteTemplate('collection-inventory', NoteTemplateCategory.lifestyle, 'Collection inventory', 'vault', type: 'table',
      description: 'Every item with condition and value',
      '## Collection: \n\n| Item | Condition | Value | Got on |\n|---|---|---|---|\n|  |  |  |  |\n\n### Wanted\n- [ ] '),
  NoteTemplate('reference-sheet', NoteTemplateCategory.lifestyle, 'Personal reference sheet', 'card', type: 'reference',
      description: 'Sizes, numbers and details to hand',
      '## Quick reference\n\n| What | Details |\n|---|---|\n| Clothes sizes |  |\n| Allergies |  |\n| Doctor |  |\n| Emergency contact |  |\n\n> [!warning] Private\n> Mark this note hidden if it holds anything sensitive.'),
  NoteTemplate('memory-collection', NoteTemplateCategory.lifestyle, 'Memory collection', 'flower', type: 'standard',
      description: 'Good moments, with photos',
      '## Memories\n\n### {date}\n**Where:** \n**Who:** \n\n\n_Add photos with /image._\n\n---\n\n### \n'),
];
