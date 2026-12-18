import 'reflect-metadata';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { EnhanceSectionDto } from './section-enhance.dto';

const valid = () => ({
  surveyId: 's1',
  surveyLevel: 'LEVEL_3',
  screenId: 'activity_roof',
  screenTitle: 'Roof',
  items: [{ id: 'o1', kind: 'observation', text: 'Slipped tiles' }],
});

const errorsOf = async (over: Record<string, unknown>) => (await validate(plainToInstance(EnhanceSectionDto, { ...valid(), ...over }))).map((e) => e.property);

describe('EnhanceSectionDto', () => {
  it('accepts a Level 3 request', async () => {
    expect(await errorsOf({})).toEqual([]);
  });

  it('refuses any other survey level: only Level 3 is enhanced', async () => {
    expect(await errorsOf({ surveyLevel: 'LEVEL_2' })).toContain('surveyLevel');
    expect(await errorsOf({ surveyLevel: 'VALUATION' })).toContain('surveyLevel');
  });

  it('needs at least one item and refuses more than sixty', async () => {
    expect(await errorsOf({ items: [] })).toContain('items');
    const many = Array.from({ length: 61 }, (_, i) => ({ id: `i${i}`, kind: 'note', text: 'x' }));
    expect(await errorsOf({ items: many })).toContain('items');
  });

  it('refuses an item of an unknown kind or with no text', async () => {
    expect(await errorsOf({ items: [{ id: 'a', kind: 'verdict', text: 'x' }] })).toContain('items');
    expect(await errorsOf({ items: [{ id: 'a', kind: 'note', text: '' }] })).toContain('items');
  });
});
