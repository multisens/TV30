// Shared definitions of the units map: states, their labels and the boxes
// where units are drawn.
import type { CollectionEntry } from 'astro:content';

export type Status = (typeof STATUSES)[number];

// A unit as the data file declares it: a grouping in scope has no status.
export type UnitEntry = CollectionEntry<'units'>['data'];

// A unit with its status, declared or derived.
export type Unit = Omit<UnitEntry, 'status'> & { status: Status };

export type Group = CollectionEntry<'groups'>['data'];

export const STATUSES = ['implemented', 'partial', 'absent', 'out'] as const;

export const STATUS_LABELS: Record<Status, string> = {
    implemented: 'Implementado',
    partial: 'Parcial',
    absent: 'No escopo, não implementado',
    out: 'Fora do escopo',
};

export const BOXES = [
    'entrypoint',
    'catalog-title',
    'catalog-main',
    'catalog-privacy',
    'catalog-guides',
    'lifecycle',
    'ginga-ncl',
    'ginga-html5',
    'core-transport',
    'core-media',
    'core-platform',
    'core-state',
    'webservices',
    'general',
] as const;

export const UNITS_DATA_PATH = 'aop-units.json';

// Nature of a unit that groups others.
export const GROUPING_NATURE = 'agrupamento';

// Widest a group can be, in grid columns (the widest grid of the map).
export const MAX_SPAN = 7;

// Orders units or groups by the first section of the standard they cite:
// numbered sections first, then the annexes, part by part.
export function bySections(a: { sections: string }, b: { sections: string }): number {
    const left = sectionKey(a.sections);
    const right = sectionKey(b.sections);
    const length = Math.min(left.length, right.length);
    for (let i = 0; i < length; i++) {
        const order = comparePart(left[i], right[i]);
        if (order !== 0) {
            return order;
        }
    }
    return left.length - right.length;
}

// The units with the status of each grouping in scope derived from its
// children in scope: all implemented gives implemented; some implemented or
// partial, partial; none, absent.
export function withDerivedStatus(entries: UnitEntry[]): Unit[] {
    return entries.map((entry) => {
        if (entry.status !== undefined) {
            return { ...entry, status: entry.status };
        }
        return { ...entry, status: groupingStatus(entry, entries) };
    });
}

// Label of a unit inside a box: the id without the namespace of the box and,
// for a unit drawn under another, without the stem of its parent.
export function unitLabel(unit: Unit, prefix: string): string {
    if (unit.parent) {
        const stem = unit.parent.replace(/-manager$/, '');
        return unit.id.replace(`${stem}-`, '');
    }
    if (prefix !== '' && unit.id.startsWith(prefix)) {
        return unit.id.slice(prefix.length);
    }
    return unit.id;
}

function groupingStatus(grouping: UnitEntry, entries: UnitEntry[]): Status {
    const children = entries.filter((unit) => {
        if (unit.id === grouping.id) {
            return false;
        }
        const byGroup = grouping.group !== undefined && unit.group === grouping.group;
        return unit.parent === grouping.id || byGroup;
    });
    const statuses = children.map((child) => {
        if (child.status === undefined) {
            throw new Error(`units map: ${child.id}, inside ${grouping.id}, is a grouping without status`);
        }
        return child.status;
    });
    const inScope = statuses.filter((status) => status !== 'out');
    if (inScope.length === 0) {
        throw new Error(`units map: grouping ${grouping.id} has no unit in scope; declare it out`);
    }
    if (inScope.every((status) => status === 'implemented')) {
        return 'implemented';
    }
    if (inScope.some((status) => status === 'implemented' || status === 'partial')) {
        return 'partial';
    }
    return 'absent';
}

function sectionKey(sections: string): (number | string)[] {
    const first = sections.split(/[,;]/)[0].trim();
    return first.split('.').map((part) => {
        const number = Number(part);
        return Number.isInteger(number) ? number : part;
    });
}

function comparePart(a: number | string, b: number | string): number {
    if (typeof a === 'number' && typeof b === 'number') {
        return a - b;
    }
    if (typeof a === 'number') {
        return -1;
    }
    if (typeof b === 'number') {
        return 1;
    }
    return a.localeCompare(b);
}
