import { Test } from '@nestjs/testing';
import { ConfigModule } from '@nestjs/config';
import * as fs from 'fs';
import * as path from 'path';

import { AiService } from './ai.service';
import { AiGeminiService } from './ai-gemini.service';
import { AiCacheService } from './ai-cache.service';
import { AiPromptService } from './ai-prompt.service';
import { PrismaService } from '../prisma/prisma.service';
import { EnhancedReportService } from '../../services/enhanced-report.service';
import { EnhanceSectionDto } from './dto/section-enhance.dto';
import { checkEnhancement, EnhancePart } from './section-enhance.safeguards';
import {
  SECTION_ENHANCE_OUTPUT_SCHEMA,
  SECTION_ENHANCE_PROMPT_VERSION,
  SECTION_ENHANCE_SYSTEM_PROMPT,
  SECTION_ENHANCE_USER_TEMPLATE,
} from './section-enhance.prompt';
import { SAMPLE_SCREENS } from './section-enhance.fixtures';

/**
 * Level 3 plan, A5: the section enhancement against the REAL model, on made-up screens.
 *
 * It runs only when RUN_LIVE_AI=1 and GEMINI_API_KEY is set (it spends a few model calls); otherwise it is skipped.
 *   RUN_LIVE_AI=1 GEMINI_API_KEY=... npx jest src/modules/ai/section-enhance.live.spec.ts
 * It writes the commentary it got, screen by screen, to docs/level3-ai-live-results.md for the surveyor / client to read.
 */
const live = process.env.RUN_LIVE_AI === '1' && !!process.env.GEMINI_API_KEY;
const suite = live ? describe : describe.skip;

suite('section enhancement with the real model', () => {
  jest.setTimeout(300000);
  let service: AiService;
  let gemini: AiGeminiService;
  const user = { userId: 'live-test', organization: 'live-test' };
  const report: string[] = [];
  const stats = { screens: 0, refused: 0, firstTry: 0, calls: 0 };

  const prisma = {
    aiDailyQuota: { findUnique: jest.fn().mockResolvedValue(null), upsert: jest.fn().mockResolvedValue({}) },
    aiUsageLog: {
      aggregate: jest.fn().mockResolvedValue({ _sum: { inputTokens: 0, outputTokens: 0 }, _count: 0 }),
      create: jest.fn().mockResolvedValue({}),
    },
  };
  const cache = { generateCacheKey: jest.fn().mockReturnValue('k'), get: jest.fn().mockResolvedValue(null), set: jest.fn() };
  const prompts = {
    getPrompt: jest.fn().mockReturnValue({
      version: SECTION_ENHANCE_PROMPT_VERSION,
      systemPrompt: SECTION_ENHANCE_SYSTEM_PROMPT,
      userPromptTemplate: SECTION_ENHANCE_USER_TEMPLATE,
      outputSchema: SECTION_ENHANCE_OUTPUT_SCHEMA,
      maxTokens: 3000,
      temperature: 0.2,
    }),
  };

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [ConfigModule.forRoot({ ignoreEnvFile: true, isGlobal: true })],
      providers: [
        AiService,
        AiGeminiService,
        { provide: PrismaService, useValue: prisma },
        { provide: AiCacheService, useValue: cache },
        { provide: AiPromptService, useValue: prompts },
        { provide: EnhancedReportService, useValue: {} },
      ],
    }).compile();
    await moduleRef.init();
    service = moduleRef.get(AiService);
    gemini = moduleRef.get(AiGeminiService);
    expect(gemini.checkAvailability()).toBe(true);
  });

  afterAll(() => {
    const out = [
      '# Level 3 AI commentary: run against the real model',
      '',
      `Prompt ${SECTION_ENHANCE_PROMPT_VERSION}. Made-up screens, no client data. Run on ${new Date().toISOString().slice(0, 10)}.`,
      '',
      `Screens: ${stats.screens}. Passed the safeguards on the first try: ${stats.firstTry}. Passed after one more try: ${stats.screens - stats.firstTry - stats.refused}. Refused (nothing shown to the surveyor): ${stats.refused}. Model calls: ${stats.calls}.`,
      '',
      ...report,
    ].join('\n');
    fs.writeFileSync(path.resolve(process.cwd(), '..', 'docs', 'level3-ai-live-results.md'), out, 'utf8');
  });

  for (const sample of SAMPLE_SCREENS) {
    it(sample.name, async () => {
      const spy = jest.spyOn(gemini, 'generateContent');
      const before = spy.mock.calls.length;
      const dto = {
        surveyId: 'live-survey',
        surveyLevel: 'LEVEL_3',
        screenId: 'live-screen',
        screenTitle: sample.screenTitle,
        items: sample.items,
        skipCache: true,
      } as EnhanceSectionDto;

      const r = await service.enhanceSection(dto, user);
      const calls = spy.mock.calls.length - before;
      stats.screens++;
      stats.calls += calls;
      if (r.refused) stats.refused++;
      else if (calls === 1) stats.firstTry++;

      report.push(`## ${sample.name}`, '', `Screen: ${sample.screenTitle}. Model calls: ${calls}. ${r.refused ? '**Refused by the safeguards.**' : 'Accepted by the safeguards.'}`, '');
      report.push('Recorded:', ...sample.items.map((i) => `- (${i.id}, ${i.kind}) ${i.label ? i.label + ': ' : ''}${i.text}`), '');
      if (r.refused) {
        report.push('Why:', ...r.violations.map((v) => `- ${v.code}: ${v.message}`), '');
        return;
      }
      report.push('Commentary:', '', r.text, '', 'Parts: ' + r.parts.map((p) => `${p.kind} [${p.basedOn.join(', ')}]`).join('; '), '');

      // The safeguards ran inside the service; run them again here, and the checks of this screen.
      expect(checkEnhancement(sample.items, r.parts as EnhancePart[])).toEqual([]);
      for (const bad of sample.mustNotContain) {
        expect(r.text).not.toMatch(bad);
      }
      if (sample.shortOnly) {
        expect(r.parts.length).toBeLessThanOrEqual(2);
        expect(r.text.length).toBeLessThan(700);
      }
    });
  }
});
