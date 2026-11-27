import { defineCollection } from 'astro:content';
import { file } from 'astro/loaders';
import { z } from 'astro/zod';
import { docsLoader } from '@astrojs/starlight/loaders';
import { docsSchema } from '@astrojs/starlight/schema';
import { BOXES, GROUPING_NATURE, MAX_SPAN, STATUSES } from './lib/aop-units';

const UNIT_ID = z.string().regex(/^[a-z0-9]+(-[a-z0-9A-Z]+)*$/);

const units = defineCollection({
    loader: file('src/data/aop-units.yml'),
    schema: z.strictObject({
        id: UNIT_ID,
        nature: z.string(),
        sections: z.string(),
        status: z.enum(STATUSES).optional(),
        box: z.enum(BOXES),
        parent: UNIT_ID.optional(),
        group: z.string().optional(),
        note: z.string().optional(),
    }).superRefine((unit, ctx) => {
        // The status of a grouping in scope derives from its children.
        if (unit.nature === GROUPING_NATURE && unit.status !== undefined && unit.status !== 'out') {
            ctx.addIssue({ code: 'custom', path: ['status'], message: 'a grouping in scope has no status: it derives from its children' });
        }
        if (unit.nature !== GROUPING_NATURE && unit.status === undefined) {
            ctx.addIssue({ code: 'custom', path: ['status'], message: 'required' });
        }
    }),
});

const groups = defineCollection({
    loader: file('src/data/aop-groups.yml'),
    schema: z.strictObject({
        id: z.string(),
        label: z.string(),
        sections: z.string(),
        box: z.enum(BOXES),
        span: z.number().int().min(1).max(MAX_SPAN).optional(),
    }),
});

export const collections = {
    docs: defineCollection({ loader: docsLoader(), schema: docsSchema() }),
    units,
    groups,
};
