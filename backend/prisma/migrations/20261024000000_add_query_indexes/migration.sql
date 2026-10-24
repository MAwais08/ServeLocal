-- Bookings by worker over time (calendar, availability) and by status (admin/dashboard).
CREATE INDEX "bookings_workerId_scheduledAt_idx" ON "bookings"("workerId", "scheduledAt");
CREATE INDEX "bookings_status_idx" ON "bookings"("status");

-- Chat history is always read newest-first per conversation.
DROP INDEX "messages_conversationId_idx";
CREATE INDEX "messages_conversationId_createdAt_idx" ON "messages"("conversationId", "createdAt");
