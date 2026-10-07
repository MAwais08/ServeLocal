-- AlterTable
ALTER TABLE "clients" ADD COLUMN "firebaseUid" TEXT;

-- AlterTable
ALTER TABLE "workers" ADD COLUMN "firebaseUid" TEXT;

-- CreateIndex
CREATE UNIQUE INDEX "clients_firebaseUid_key" ON "clients"("firebaseUid");

-- CreateIndex
CREATE UNIQUE INDEX "workers_firebaseUid_key" ON "workers"("firebaseUid");
