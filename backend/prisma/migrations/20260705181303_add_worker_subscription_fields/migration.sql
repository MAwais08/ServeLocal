-- CreateEnum
CREATE TYPE "SubscriptionStatus" AS ENUM ('INACTIVE', 'TRIALING', 'ACTIVE', 'PAST_DUE', 'CANCELLED');

-- AlterTable
ALTER TABLE "worker_profiles" ADD COLUMN     "currentPeriodEnd" TIMESTAMP(3),
ADD COLUMN     "stripeCustomerId" TEXT,
ADD COLUMN     "stripeSubscriptionId" TEXT,
ADD COLUMN     "subscriptionStatus" "SubscriptionStatus" NOT NULL DEFAULT 'INACTIVE';

-- CreateIndex
CREATE UNIQUE INDEX "worker_profiles_stripeCustomerId_key" ON "worker_profiles"("stripeCustomerId");

-- CreateIndex
CREATE UNIQUE INDEX "worker_profiles_stripeSubscriptionId_key" ON "worker_profiles"("stripeSubscriptionId");
