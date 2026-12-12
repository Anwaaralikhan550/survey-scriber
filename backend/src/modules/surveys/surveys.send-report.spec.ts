// Client file of 11 Dec 2026: "The send report by server does not send DOCX but only PDF, and the PDF did not arrive in my inbox."
import { BadRequestException, ServiceUnavailableException } from '@nestjs/common';
import { SurveyStatus, UserRole } from '@prisma/client';
import { SurveysService } from './surveys.service';

describe('SurveysService: send the report by e-mail (PDF, Word or both) and store the Word file', () => {
  const user = { id: 'u1', role: UserRole.SURVEYOR, email: 'surveyor@example.com', firstName: 'Sam', lastName: 'Lee' };
  const survey = {
    id: 's1',
    userId: 'u1',
    title: '12 High Street',
    jobRef: 'HS2026',
    type: 'INSPECTION',
    reportPdfPath: 'reports/s1/a.pdf',
    reportDocxPath: 'reports/s1/b.docx',
    deletedAt: null,
    status: SurveyStatus.COMPLETED,
  };
  const prisma = { survey: { findUnique: jest.fn(), update: jest.fn() } };
  const storage = { retrieve: jest.fn(), store: jest.fn() };
  const audit = { log: jest.fn() };
  let service: SurveysService;
  let mail: { sendSurveyReportEmail: jest.Mock; canSend?: boolean };

  beforeEach(() => {
    jest.clearAllMocks();
    prisma.survey.findUnique.mockResolvedValue({ ...survey });
    storage.retrieve.mockImplementation(async (path: string) => Buffer.from(path));
    storage.store.mockResolvedValue('reports/s1/new.docx');
    mail = { sendSurveyReportEmail: jest.fn().mockResolvedValue(true), canSend: true };
    service = new SurveysService(prisma as never, storage as never, audit as never, { dispatch: jest.fn() } as never);
  });

  it('sends the PDF only when nothing else is asked (older phones)', async () => {
    const r = await service.sendSurveyReport('s1', 'c@example.com', user, mail);
    expect(mail.sendSurveyReportEmail).toHaveBeenCalledWith('c@example.com', '12 High Street', { pdf: Buffer.from('reports/s1/a.pdf') }, 'Sam Lee', expect.anything());
    expect(r.sent).toEqual(['pdf']);
  });

  it('sends the Word file when it is asked', async () => {
    const r = await service.sendSurveyReport('s1', 'c@example.com', user, mail, 'docx');
    expect(mail.sendSurveyReportEmail.mock.calls[0][2]).toEqual({ docx: Buffer.from('reports/s1/b.docx') });
    expect(r.sent).toEqual(['docx']);
  });

  it('sends both files in one e-mail', async () => {
    const r = await service.sendSurveyReport('s1', 'c@example.com', user, mail, 'both');
    expect(mail.sendSurveyReportEmail.mock.calls[0][2]).toEqual({ pdf: Buffer.from('reports/s1/a.pdf'), docx: Buffer.from('reports/s1/b.docx') });
    expect(r.sent).toEqual(['pdf', 'docx']);
    expect(audit.log).toHaveBeenCalledWith(expect.objectContaining({ metadata: expect.objectContaining({ format: 'both' }) }));
  });

  it('says so when the Word file was never stored', async () => {
    prisma.survey.findUnique.mockResolvedValue({ ...survey, reportDocxPath: null });
    await expect(service.sendSurveyReport('s1', 'c@example.com', user, mail, 'docx')).rejects.toThrow(BadRequestException);
    await expect(service.sendSurveyReport('s1', 'c@example.com', user, mail, 'both')).rejects.toThrow(/Word/);
    expect(mail.sendSurveyReportEmail).not.toHaveBeenCalled();
  });

  it('does not say "sent" when the server has no way to send mail', async () => {
    mail.canSend = false;
    await expect(service.sendSurveyReport('s1', 'c@example.com', user, mail)).rejects.toThrow(ServiceUnavailableException);
    expect(mail.sendSurveyReportEmail).not.toHaveBeenCalled();
    expect(audit.log).not.toHaveBeenCalled();
  });

  it('a mail that fails is an error, not a success', async () => {
    mail.sendSurveyReportEmail.mockResolvedValue(false);
    await expect(service.sendSurveyReport('s1', 'c@example.com', user, mail)).rejects.toThrow(BadRequestException);
  });

  it('stores the Word file next to the PDF', async () => {
    const r = await service.uploadReportDocx('s1', Buffer.from('docx'), user);
    expect(storage.store).toHaveBeenCalledWith('reports/s1', expect.any(String), Buffer.from('docx'), 'docx');
    expect(prisma.survey.update).toHaveBeenCalledWith({ where: { id: 's1' }, data: { reportDocxPath: 'reports/s1/new.docx' } });
    expect(r).toEqual({ success: true, storagePath: 'reports/s1/new.docx' });
  });

  it('the PDF upload still sets the PDF path', async () => {
    storage.store.mockResolvedValue('reports/s1/new.pdf');
    await service.uploadReportPdf('s1', Buffer.from('%PDF-'), user);
    expect(prisma.survey.update).toHaveBeenCalledWith({ where: { id: 's1' }, data: { reportPdfPath: 'reports/s1/new.pdf' } });
  });
});
