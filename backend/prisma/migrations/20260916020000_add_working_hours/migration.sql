-- CreateTable
CREATE TABLE "working_hours" (
    "id" TEXT NOT NULL,
    "workerId" TEXT NOT NULL,
    "weekday" INTEGER NOT NULL,
    "isOpen" BOOLEAN NOT NULL DEFAULT true,
    "startTime" TEXT,
    "endTime" TEXT,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "working_hours_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "working_hours_workerId_idx" ON "working_hours"("workerId");

-- CreateIndex
CREATE UNIQUE INDEX "working_hours_workerId_weekday_key" ON "working_hours"("workerId", "weekday");

-- AddForeignKey
ALTER TABLE "working_hours" ADD CONSTRAINT "working_hours_workerId_fkey" FOREIGN KEY ("workerId") REFERENCES "workers"("id") ON DELETE CASCADE ON UPDATE CASCADE;
