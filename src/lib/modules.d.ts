declare module './Strings.js' {
  export function weekdayName(lang: string, jsDay: number): string;
  export function weekdayShort(lang: string, mondayFirstIndex: number): string;
  export function monthName(lang: string, month0: number): string;
  export function monthShortName(lang: string, month0: number): string;
  export function resolveLang(setting: string, localeName?: string): 'tr' | 'en';
  export function translate(lang: string, text: string, a?: string | number, b?: string | number): string;
}

declare module './Holidays.js' {
  export function forDate(
    year: number,
    month: number,
    dayOfMonth: number,
    lang: string,
    showOfficial: boolean,
    showSpecial: boolean
  ): { official: string[]; special: string[] };
}

declare module './CalendarEvents.js' {
  import type { CalendarEvent } from './types';
  export function parse(json: string): CalendarEvent[];
  export function serialize(list: CalendarEvent[]): string;
  export function add(list: CalendarEvent[], ev: Partial<CalendarEvent>): CalendarEvent[];
  export function remove(list: CalendarEvent[], id: string): CalendarEvent[];
  export function forDate(list: CalendarEvent[], year: number, month: number, day: number): CalendarEvent[];
  export function nextUp(
    startY: number,
    startM: number,
    startD: number,
    daysAhead: number,
    lookup: (y: number, m: number, d: number) => { official: string[]; special: string[]; personal: CalendarEvent[] }
  ): { year: number; month: number; day: number; title: string; daysAway: number } | null;
}

declare module './DailyLog.js' {
  import type { DailyLogMap } from './types';
  export function dayKey(date: Date): string;
  export function parse(json: string): DailyLogMap;
  export function serialize(logs: DailyLogMap): string;
  export function prune(logs: DailyLogMap, today: Date, keepDays: number): DailyLogMap;
  export function addWork(logs: DailyLogMap, key: string, seconds: number): DailyLogMap;
  export function addBreak(logs: DailyLogMap, key: string, seconds: number): DailyLogMap;
  export function addSession(logs: DailyLogMap, key: string): DailyLogMap;
  export function workSeconds(logs: DailyLogMap, key: string): number;
  export function weekStats(
    logs: DailyLogMap,
    today: Date,
    days: number
  ): Array<{ key: string; weekday: number; hours: number; isToday: boolean }>;
  export function heat(
    logs: DailyLogMap,
    today: Date,
    weeks: number
  ): Array<{ key: string; seconds: number; future: boolean }>;
  export function streak(logs: DailyLogMap, today: Date, minSeconds: number): number;
  export function totalSeconds(logs: DailyLogMap, today: Date, days: number): number;
  export function formatHM(seconds: number): { h: number; m: number };
}

declare module './Todos.js' {
  import type { TodoList, TodoTask } from './types';
  export function parse(json: string): TodoTask[];
  export function serialize(list: TodoTask[]): string;
  export function add(list: TodoTask[], text: string, pinned: boolean, now: number): TodoTask[];
  export function toggle(list: TodoTask[], id: string, now: number): TodoTask[];
  export function togglePin(list: TodoTask[], id: string): TodoTask[];
  export function setColor(list: TodoTask[], id: string, color: string): TodoTask[];
  export function duplicateTask(list: TodoTask[], id: string, now: number): TodoTask[];
  export function moveTask(list: TodoTask[], id: string, direction: number): TodoTask[];
  export function edit(list: TodoTask[], id: string, text: string): TodoTask[];
  export function remove(list: TodoTask[], id: string): TodoTask[];
  export function clearDone(list: TodoTask[]): TodoTask[];
  export function retentionMs(code: string): number;
  export function purge(list: TodoTask[], now: number, keepMs: number): TodoTask[];
  export function openTasks(list: TodoTask[]): TodoTask[];
  export function doneTasks(list: TodoTask[]): TodoTask[];
  export function parseLists(json: string): TodoList[];
  export function serializeLists(lists: TodoList[]): string;
  export function listById(lists: TodoList[], id: string): TodoList | null;
  export function migrate(oldTasks: TodoTask[], name: string): TodoList[];
  export function addList(lists: TodoList[], name: string): { lists: TodoList[]; id: string };
  export function renameList(lists: TodoList[], id: string, name: string): TodoList[];
  export function removeList(lists: TodoList[], id: string): TodoList[];
  export function setNotes(lists: TodoList[], id: string, text: string): TodoList[];
  export function updateTasks(lists: TodoList[], id: string, fn: (tasks: TodoTask[]) => TodoTask[]): TodoList[];
  export function purgeAll(lists: TodoList[], now: number, keepMs: number): TodoList[];
  export function textToTasks(text: string): string[];
  export function addMany(tasks: TodoTask[], texts: string[], now: number): TodoTask[];
  export function listToMarkdown(list: TodoList | null): string;
}

declare module './QuoteLibrary.js' {
  export function getCuratedQuote(
    archetype: string,
    progressRatio: number,
    excludeText: string,
    lang: string
  ): { text: string; author: string };
  export function resolveLibrary(lang: string): unknown;
}

declare module './QuoteClient.js' {
  export const DEFAULT_QUOTE_TEXT: string;
  export const DEFAULT_QUOTE_AUTHOR: string;
  export function cleanQuoteText(text: string): string;
  export function cleanQuoteAuthor(author: string): string;
  export function parseModelContent(content: string): { text: string; author: string } | null;
  export function fetchQuote(
    params: Record<string, unknown>,
    quoteLibrary: unknown,
    callbacks: { onSuccess: (text: string, author: string) => void; onComplete?: () => void }
  ): void;
}
