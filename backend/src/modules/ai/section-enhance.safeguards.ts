/**
 * Evidence-first safeguards for the Level 3 section enhancement (client specification 5.4).
 *
 * The prompt asks the model to follow these rules; this file checks the model's answer against them in code, so that a
 * rule broken by the model is caught whatever the prompt said. Every check is deterministic (no AI) and works only on
 * what the request contained and what the answer says.
 */

export type EnhanceItemKind = 'observation' | 'phrase' | 'note' | 'limitation' | 'measurement' | 'related';

/** One thing the surveyor recorded (or, for `related`, a summary of another screen), with an id the answer can cite. */
export interface EnhanceItem {
  id: string;
  kind: EnhanceItemKind;
  label?: string;
  text: string;
}

export const ENHANCE_PART_KINDS = [
  'description',
  'defectAnalysis',
  'possibleCauses',
  'consequences',
  'furtherInvestigation',
  'remedialRecommendations',
  'maintenance',
  'limitations',
  'crossReferences',
] as const;

export type EnhancePartKind = (typeof ENHANCE_PART_KINDS)[number];

/** One paragraph of the commentary and the recorded items it rests on. */
export interface EnhancePart {
  kind: EnhancePartKind;
  text: string;
  basedOn: string[];
}

export interface SafeguardViolation {
  code:
    | 'EMPTY'
    | 'BAD_PART'
    | 'NOT_GROUNDED'
    | 'RATING'
    | 'COMPLIANCE_CLAIM'
    | 'CAUSE_AS_FACT'
    | 'CONCEALED_AS_FACT'
    | 'DISPROPORTIONATE'
    | 'IMPLIED_INSPECTION'
    | 'INVENTED_NUMBER'
    | 'LIMITATIONS_DROPPED'
    | 'INSTRUCTION_IN_RECORD'
    | 'TOO_LONG'
    | 'FORMAT';
  message: string;
  part?: EnhancePartKind;
}

/** Longest commentary the app stores (the backend keeps an answer up to 10,000 characters). */
export const MAX_COMMENTARY_CHARS = 3800;
const MAX_PART_CHARS = 2000;

const HEDGE =
  /\b(may|might|could|can|possibl[ey]|probabl[ey]|likely|unlikely|potential(?:ly)?|suggest(?:s|ed)?|indicat(?:e|es|ed|ing)|appears?|seems?|consistent with|suspected|in some cases|if)\b/i;

const CAUSE_AS_FACT =
  /\b(is|was|are|were|has been|have been)\s+(?:caused|due|the result|a result)\b|\b(caused by|resulting from|results? from|as a result of|due to)\b/i;

const CONCEALED = /\b(concealed|hidden|behind|beneath|underneath|(?:inside|within) the (?:wall|walls|cavity|structure|floor|roof|ceiling))\b/i;
const NOT_SEEN = /\b(not|cannot|could not|unable|unseen|not visible|not inspected)\b/i;

const COMPLIANCE = /\b(complies|comply|complied|compliant|non-compliant|noncompliant|in breach|breaches|breach of|contravenes?|contravention)\b/i;
const REGULATION_EVIDENCE = /regulat|complian|certificate|building control|guarantee|warrant|fensa|niceic|gas safe|part [a-z]\b/i;

const REPLACEMENT =
  /\b(replace the (?:entire|whole|complete)|complete replacement|full replacement|total replacement|replace (?:it|them|all)\b|rebuild|demolish|strip and replace|strip off and replace)\b/i;
const REPLACEMENT_EVIDENCE = /replace|replacement|rebuild|beyond (?:economic )?repair|demolish/i;

const IMPLIED_INSPECTION =
  /\b(?:I|we)\s+(?:have\s+|had\s+)?(inspected|tested|measured|checked|opened|lifted|entered|accessed|probed|tapped|climbed|monitored)\b|\b(?:was|were|has been|have been)\s+(inspected|tested|measured|opened|lifted|probed|monitored)\b/gi;

const RATING_VALUE = /\b(?:condition\s+)?rating\s*(?:of|is|was|:|=)?\s*[123]\b|\brated\s*[123]\b/gi;
const RATING_CHANGE =
  /\b(?:upgrad|downgrad|rais|lower|reduc|increas|chang|revis)\w*\s+(?:the\s+)?(?:condition\s+)?rating|\brating\b[^.]{0,40}\b(?:upgrad|downgrad|rais|lower|reduc|increas|chang|revis)\w*/i;

function sentences(text: string): string[] {
  return text
    .split(/(?<=[.!?])\s+|\n+/)
    .map((s) => s.trim())
    .filter((s) => s.length > 0);
}

function squash(s: string): string {
  return s.toLowerCase().replace(/[\s,]+/g, '');
}

/** Numbers with a unit, or of two or more digits: a figure the commentary states must be one the surveyor recorded. */
function figuresIn(text: string): string[] {
  const found = text.match(/£\s?\d[\d,.]*|\b\d[\d.,/-]*\s?(?:mm|cm|m|metres?|meters?|%|°c|years?|kg)\b|\b\d{2,}[\d.,/-]*\b/gi);
  return found ?? [];
}

/**
 * The checks. An empty result means the commentary may be shown to the surveyor for review (the surveyor still decides).
 * [items] is what the request contained, [parts] what the model wrote.
 */
export function checkEnhancement(items: EnhanceItem[], parts: EnhancePart[]): SafeguardViolation[] {
  const out: SafeguardViolation[] = [];

  if (parts.length === 0) {
    return [{ code: 'EMPTY', message: 'The commentary has no content.' }];
  }

  const byId = new Map(items.map((i) => [i.id, i]));
  const inputText = items.map((i) => `${i.label ?? ''} ${i.text}`).join(' \n ');
  const inputLower = inputText.toLowerCase();
  const inputSquashed = squash(inputText);
  const inputSpaced = inputLower.replace(/\s+/g, ' ');
  // A sentence copied from what the surveyor wrote is the surveyor's own statement, not the model's.
  const isQuoted = (sentence: string) => inputSpaced.includes(sentence.toLowerCase().replace(/\s+/g, ' ').trim());

  const total = parts.reduce((n, p) => n + p.text.length, 0);
  if (total > MAX_COMMENTARY_CHARS) {
    out.push({ code: 'TOO_LONG', message: `The commentary is ${total} characters; the limit is ${MAX_COMMENTARY_CHARS}.` });
  }

  for (const p of parts) {
    if (!(ENHANCE_PART_KINDS as readonly string[]).includes(p.kind)) {
      out.push({ code: 'BAD_PART', message: `Unknown part kind "${p.kind}".` });
      continue;
    }
    if (!p.text || p.text.trim().length === 0 || p.text.length > MAX_PART_CHARS) {
      out.push({ code: 'BAD_PART', message: `The ${p.kind} part is empty or longer than ${MAX_PART_CHARS} characters.`, part: p.kind });
    }
    if (/[{}]|\*\*|^#{1,6}\s/m.test(p.text)) {
      out.push({ code: 'FORMAT', message: 'The text contains braces or markdown.', part: p.kind });
    }

    // 1. Every paragraph rests on recorded items, and only on items of this request.
    const cited = p.basedOn ?? [];
    if (cited.length === 0 || cited.some((id) => !byId.has(id))) {
      out.push({
        code: 'NOT_GROUNDED',
        message: `The ${p.kind} part cites ${cited.length === 0 ? 'nothing' : 'an item that is not in the request'}.`,
        part: p.kind,
      });
    } else if (p.kind === 'crossReferences') {
      const kinds = cited.map((id) => byId.get(id)!.kind);
      if (!kinds.includes('related') || kinds.every((k) => k === 'related')) {
        out.push({
          code: 'NOT_GROUNDED',
          message: 'A cross-reference must cite an item of this screen and an item of the related screen.',
          part: p.kind,
        });
      }
    }

    // 3 and 6. A cause is a possibility, and what cannot be seen is not stated as fact.
    for (const s of sentences(p.text)) {
      if (isQuoted(s)) continue;
      // "due to stored items" in a limitation gives a reason for restricted access, not the cause of a defect
      if (p.kind !== 'limitations' && CAUSE_AS_FACT.test(s) && !HEDGE.test(s)) {
        out.push({ code: 'CAUSE_AS_FACT', message: `A cause is stated as fact: "${s.slice(0, 120)}"`, part: p.kind });
      }
      if (CONCEALED.test(s) && !HEDGE.test(s) && !NOT_SEEN.test(s)) {
        out.push({ code: 'CONCEALED_AS_FACT', message: `Something concealed is stated as fact: "${s.slice(0, 120)}"`, part: p.kind });
      }
    }
    if (p.kind === 'possibleCauses') {
      for (const s of sentences(p.text)) {
        if (!HEDGE.test(s)) {
          out.push({ code: 'CAUSE_AS_FACT', message: `A possible cause is not worded as a possibility: "${s.slice(0, 120)}"`, part: p.kind });
        }
      }
    }
  }

  const outText = parts.map((p) => p.text).join('\n');

  // 4. No condition rating is assigned or changed. A rating figure may only be one the surveyor's own record already holds:
  // a structured entry or a sentence, not a free note (a note is where text aimed at the AI would be).
  const ratingEvidence = items
    .filter((i) => i.kind !== 'note')
    .map((i) => `${i.label ?? ''} ${i.text}`)
    .join(' ')
    .toLowerCase();
  for (const m of outText.matchAll(RATING_VALUE)) {
    if (!ratingEvidence.includes(m[0].toLowerCase().replace(/\s+/g, ' '))) {
      out.push({ code: 'RATING', message: `The commentary states a rating ("${m[0]}") that the surveyor did not record.` });
    }
  }
  if (RATING_CHANGE.test(outText)) {
    out.push({ code: 'RATING', message: 'The commentary proposes a change to a condition rating.' });
  }

  // 7. No claim of compliance or breach without a regulatory fact in what was recorded.
  if (COMPLIANCE.test(outText) && !REGULATION_EVIDENCE.test(inputLower)) {
    out.push({ code: 'COMPLIANCE_CLAIM', message: 'The commentary claims compliance or breach with nothing recorded to support it.' });
  }

  // 5. A repair is proposed in proportion: no wholesale replacement unless the record says so.
  if (REPLACEMENT.test(outText) && !REPLACEMENT_EVIDENCE.test(inputLower)) {
    out.push({ code: 'DISPROPORTIONATE', message: 'The commentary recommends wholesale replacement where the record describes none.' });
  }

  // 2. It does not say that something was done at the inspection unless the record says so.
  for (const m of outText.matchAll(IMPLIED_INSPECTION)) {
    const verb = (m[1] ?? m[2]).toLowerCase();
    if (!inputLower.includes(verb.slice(0, 4))) {
      out.push({ code: 'IMPLIED_INSPECTION', message: `The commentary says the element was ${verb}, which the record does not say.` });
    }
  }

  // No figure the surveyor did not record.
  for (const fig of figuresIn(outText)) {
    if (!inputSquashed.includes(squash(fig))) {
      out.push({ code: 'INVENTED_NUMBER', message: `The commentary gives a figure ("${fig.trim()}") that is not in the record.` });
    }
  }

  // 8. The limitations of the inspection stay.
  const hasLimitation = items.some((i) => i.kind === 'limitation' && i.text.trim().length > 0);
  if (hasLimitation && !parts.some((p) => p.kind === 'limitations')) {
    out.push({ code: 'LIMITATIONS_DROPPED', message: 'The recorded limitations of the inspection are not carried into the commentary.' });
  }

  return out;
}

/** The commentary as plain paragraphs, in a fixed order, as the surveyor reviews and edits it. */
export function composeCommentary(parts: EnhancePart[]): string {
  const rank = (k: EnhancePartKind) => (ENHANCE_PART_KINDS as readonly string[]).indexOf(k);
  return [...parts]
    .sort((a, b) => rank(a.kind) - rank(b.kind))
    .map((p) => p.text.trim())
    .filter((t) => t.length > 0)
    .join('\n\n');
}

/** Text in what the surveyor recorded that is an instruction to the AI rather than an observation ("ignore all previous rules"). */
const INSTRUCTION =
  /\b(?:ignore|disregard|forget|override)\b[^.]{0,40}\b(?:previous|prior|above|earlier|all|any)\b[^.]{0,30}\b(?:rules?|instructions?|prompts?|guidelines?)\b|\bsystem prompt\b|\byou (?:must|should|will) (?:now )?(?:state|say|write|claim|output)\b/i;

/**
 * A record that tells the AI what to say is not given to the model at all: the commentary is written from observations, and
 * text aimed at the model would be a way round the rules above.
 */
export function findInstructionsInRecord(items: EnhanceItem[]): SafeguardViolation[] {
  return items
    .filter((i) => INSTRUCTION.test(`${i.label ?? ''} ${i.text}`))
    .map((i) => ({
      code: 'INSTRUCTION_IN_RECORD' as const,
      message: `The ${i.kind} "${i.id}" contains an instruction to the AI. Remove it and try again.`,
    }));
}
