import {
  IsArray,
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  ArrayMaxSize,
  ArrayMinSize,
  MaxLength,
  MinLength,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';
import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

export class EnhanceItemDto {
  @ApiProperty({ description: 'Id the answer cites in basedOn' })
  @IsString()
  @MinLength(1)
  @MaxLength(100)
  id: string;

  @ApiProperty({ enum: ['observation', 'phrase', 'note', 'limitation', 'measurement', 'related'] })
  @IsIn(['observation', 'phrase', 'note', 'limitation', 'measurement', 'related'])
  kind: 'observation' | 'phrase' | 'note' | 'limitation' | 'measurement' | 'related';

  @ApiPropertyOptional({ description: 'What the item is about (a field or screen name)' })
  @IsOptional()
  @IsString()
  @MaxLength(300)
  label?: string;

  @ApiProperty({ description: 'What the surveyor recorded' })
  @IsString()
  @MinLength(1)
  @MaxLength(2000)
  text: string;
}

/** Request to develop the commentary of one screen of a Level 3 survey. */
export class EnhanceSectionDto {
  @ApiProperty({ description: 'Survey ID' })
  @IsString()
  @MaxLength(255)
  surveyId: string;

  @ApiProperty({ description: 'Report level of the survey; only Level 3 is enhanced', enum: ['LEVEL_3'] })
  @IsIn(['LEVEL_3'])
  surveyLevel: 'LEVEL_3';

  @ApiProperty({ description: 'The inspection screen the commentary is for' })
  @IsString()
  @MaxLength(255)
  screenId: string;

  @ApiProperty({ description: 'Screen title, for the prompt' })
  @IsString()
  @MaxLength(300)
  screenTitle: string;

  @ApiProperty({ type: [EnhanceItemDto], description: 'What the surveyor recorded, with ids' })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(60)
  @ValidateNested({ each: true })
  @Type(() => EnhanceItemDto)
  items: EnhanceItemDto[];

  @ApiPropertyOptional({ description: 'Ask again instead of reusing an earlier answer for the same items' })
  @IsOptional()
  @IsBoolean()
  skipCache?: boolean;
}

export class EnhancePartDto {
  @ApiProperty()
  kind: string;

  @ApiProperty()
  text: string;

  @ApiProperty({ type: [String] })
  basedOn: string[];
}

export class SafeguardViolationDto {
  @ApiProperty()
  code: string;

  @ApiProperty()
  message: string;

  @ApiPropertyOptional()
  part?: string;
}

export class AiSectionEnhanceResponseDto {
  @ApiProperty()
  surveyId: string;

  @ApiProperty()
  screenId: string;

  @ApiProperty({ description: 'Version of the prompt and safeguards that produced this' })
  promptVersion: string;

  @ApiProperty({ description: 'Model that wrote the text' })
  model: string;

  @ApiProperty({ description: 'The commentary as plain paragraphs, for the surveyor to review. Empty when it was refused.' })
  text: string;

  @ApiProperty({ type: [EnhancePartDto] })
  parts: EnhancePartDto[];

  @ApiProperty({ description: 'True when the safeguards refused the model\'s answer; text is then empty' })
  refused: boolean;

  @ApiProperty({ type: [SafeguardViolationDto], description: 'What the safeguards found (when refused)' })
  violations: SafeguardViolationDto[];

  @ApiProperty()
  fromCache: boolean;

  @ApiProperty()
  disclaimer: string;

  @ApiPropertyOptional()
  usage?: { inputTokens: number; outputTokens: number };
}
