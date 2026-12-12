import { IsEmail, IsIn, IsOptional, MaxLength } from 'class-validator';
import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

export class SendReportDto {
  @ApiProperty({
    description: 'Recipient email address',
    example: 'client@example.com',
  })
  @IsEmail({}, { message: 'Must be a valid email address' })
  @MaxLength(254, { message: 'Email address is too long' })
  email: string;

  @ApiPropertyOptional({
    description: 'What to send: the PDF, the Word file, or both',
    example: 'both',
    enum: ['pdf', 'docx', 'both'],
    default: 'pdf',
  })
  @IsOptional()
  @IsIn(['pdf', 'docx', 'both'])
  format?: 'pdf' | 'docx' | 'both';
}

export class SendReportResponseDto {
  @ApiProperty({ example: true })
  success: boolean;

  @ApiProperty({ example: 'Report sent to client@example.com' })
  message: string;

  @ApiProperty({ example: 'client@example.com' })
  recipientEmail: string;

  @ApiProperty({ example: ['pdf', 'docx'], description: 'The files that were sent' })
  sent: string[];
}
