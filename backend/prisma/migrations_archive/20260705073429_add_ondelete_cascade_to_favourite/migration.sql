-- DropForeignKey
ALTER TABLE "favourites" DROP CONSTRAINT "favourites_clientId_fkey";

-- AddForeignKey
ALTER TABLE "favourites" ADD CONSTRAINT "favourites_clientId_fkey" FOREIGN KEY ("clientId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
