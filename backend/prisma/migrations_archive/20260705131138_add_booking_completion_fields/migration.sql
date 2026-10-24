-- AlterTable
ALTER TABLE "bookings" ADD COLUMN     "cashConfirmed" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "finalAmount" DECIMAL(10,2);
