-- AlterTable
ALTER TABLE "workers" ADD COLUMN "vacationMode" BOOLEAN NOT NULL DEFAULT false;

-- CreateTable
CREATE TABLE "blocked_dates" (
    "id" TEXT NOT NULL,
    "workerId" TEXT NOT NULL,
    "date" DATE NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "blocked_dates_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "blocked_dates_workerId_idx" ON "blocked_dates"("workerId");

-- CreateIndex
CREATE UNIQUE INDEX "blocked_dates_workerId_date_key" ON "blocked_dates"("workerId", "date");

-- AddForeignKey
ALTER TABLE "blocked_dates" ADD CONSTRAINT "blocked_dates_workerId_fkey" FOREIGN KEY ("workerId") REFERENCES "workers"("id") ON DELETE CASCADE ON UPDATE CASCADE;
