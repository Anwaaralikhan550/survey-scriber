-- The Word version of the report the phone exported last (client, 11 Dec 2026: the server e-mail sent the PDF only).
ALTER TABLE "surveys" ADD COLUMN IF NOT EXISTS "report_docx_path" VARCHAR(500);
