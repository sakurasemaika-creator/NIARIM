import { forbidden } from "../../lib/response";

/**
 * `DELETE /works/{id}`: a posted work is not deleted from inside NIARIM.
 * The owner takes a work off the Work Plaza by making it private
 * (`PATCH /works/{id}` with `isNiarimPublished: false`) and manages or
 * deletes the video itself in YouTube Studio.
 *
 * The route stays so that an older app or a modified client gets a clear
 * refusal instead of "no route"; it reads and writes nothing. A work is
 * still replaced by its ID-only tombstone when its account is erased
 * (batch/accountErasure.ts), and when the daily YouTube status check finds
 * its video deleted on YouTube twice, a day apart (lib/youtubeStatus.ts).
 */
export async function deleteWork(): Promise<never> {
  forbidden(
    "作品広場の作品は削除できません。作品広場から外すときは非公開にしてください",
    "WORK_DELETION_DISABLED",
  );
}
