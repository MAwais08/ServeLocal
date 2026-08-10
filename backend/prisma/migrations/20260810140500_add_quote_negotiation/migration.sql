-- CreateEnum
CREATE TYPE "QuoteSenderRole" AS ENUM ('CLIENT', 'WORKER');

-- CreateEnum
CREATE TYPE "QuoteStatus" AS ENUM ('PENDING', 'ACCEPTED', 'DECLINED', 'SUPERSEDED');

-- CreateTable
CREATE TABLE "quotes" (
    "id" TEXT NOT NULL,
    "conversationId" TEXT NOT NULL,
    "gigId" TEXT,
    "jobPostId" TEXT,
    "senderRole" "QuoteSenderRole" NOT NULL,
    "senderId" TEXT NOT NULL,
    "price" DECIMAL(10,2) NOT NULL,
    "proposedAt" TIMESTAMP(3),
    "message" TEXT,
    "status" "QuoteStatus" NOT NULL DEFAULT 'PENDING',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "quotes_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "quotes_conversationId_idx" ON "quotes"("conversationId");

-- AddForeignKey
ALTER TABLE "quotes" ADD CONSTRAINT "quotes_conversationId_fkey" FOREIGN KEY ("conversationId") REFERENCES "conversations"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "quotes" ADD CONSTRAINT "quotes_gigId_fkey" FOREIGN KEY ("gigId") REFERENCES "gigs"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "quotes" ADD CONSTRAINT "quotes_jobPostId_fkey" FOREIGN KEY ("jobPostId") REFERENCES "job_posts"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AlterTable: Add fields to bookings
ALTER TABLE "bookings" ADD COLUMN "gigId" TEXT,
ADD COLUMN "jobPostId" TEXT,
ADD COLUMN "quoteId" TEXT;

-- AlterTable: Add fields to messages
ALTER TABLE "messages" ADD COLUMN "quoteId" TEXT;

-- AddForeignKey: bookings -> gigs
ALTER TABLE "bookings" ADD CONSTRAINT "bookings_gigId_fkey" FOREIGN KEY ("gigId") REFERENCES "gigs"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey: bookings -> job_posts
ALTER TABLE "bookings" ADD CONSTRAINT "bookings_jobPostId_fkey" FOREIGN KEY ("jobPostId") REFERENCES "job_posts"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey: bookings -> quotes
ALTER TABLE "bookings" ADD CONSTRAINT "bookings_quoteId_fkey" FOREIGN KEY ("quoteId") REFERENCES "quotes"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey: messages -> quotes
ALTER TABLE "messages" ADD CONSTRAINT "messages_quoteId_fkey" FOREIGN KEY ("quoteId") REFERENCES "quotes"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- CreateIndex: unique constraint on bookings.quoteId
CREATE UNIQUE INDEX "bookings_quoteId_key" ON "bookings"("quoteId");
