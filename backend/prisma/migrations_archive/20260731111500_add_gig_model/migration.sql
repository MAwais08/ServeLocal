-- CreateEnum
CREATE TYPE "GigPriceType" AS ENUM ('FIXED', 'HOURLY', 'STARTING_AT');

-- CreateTable
CREATE TABLE "gigs" (
    "id" TEXT NOT NULL,
    "workerId" TEXT NOT NULL,
    "categoryId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "price" DECIMAL(10,2) NOT NULL,
    "priceType" "GigPriceType" NOT NULL DEFAULT 'FIXED',
    "estimatedDurationMinutes" INTEGER,
    "photoUrls" TEXT[],
    "active" BOOLEAN NOT NULL DEFAULT true,
    "viewsCount" INTEGER NOT NULL DEFAULT 0,
    "bookingsCount" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "gigs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "gigs_workerId_idx" ON "gigs"("workerId");

-- CreateIndex
CREATE INDEX "gigs_categoryId_active_idx" ON "gigs"("categoryId", "active");

-- AddForeignKey
ALTER TABLE "gigs" ADD CONSTRAINT "gigs_workerId_fkey" FOREIGN KEY ("workerId") REFERENCES "workers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "gigs" ADD CONSTRAINT "gigs_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "categories"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
