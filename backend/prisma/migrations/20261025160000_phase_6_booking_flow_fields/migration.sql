-- AlterTable
ALTER TABLE "workers" ADD COLUMN "timeZone" TEXT;

-- AlterTable
ALTER TABLE "bookings" ADD COLUMN "issueType" TEXT,
ADD COLUMN "accessNotes" TEXT,
ADD COLUMN "timeZone" TEXT,
ADD COLUMN "cancelledBy" "UserRole";
