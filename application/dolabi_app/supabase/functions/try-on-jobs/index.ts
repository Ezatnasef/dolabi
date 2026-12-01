import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const bucket = "try-on-media";
const allowedErrors = new Set([
  "INVALID_IMAGE",
  "UNSUPPORTED_IMAGE",
  "IMAGE_TOO_LARGE",
  "GARMENT_NOT_FOUND",
  "GPU_UNAVAILABLE",
  "MODEL_LOAD_FAILED",
  "CUDA_OUT_OF_MEMORY",
  "INFERENCE_TIMEOUT",
  "STORAGE_DOWNLOAD_FAILED",
  "STORAGE_UPLOAD_FAILED",
  "JOB_LEASE_LOST",
  "WORKER_RESTARTED",
  "DATABASE_UPDATE_FAILED",
]);
const safeMessages: Record<string, string> = {
  INVALID_IMAGE: "The selected image is invalid.",
  UNSUPPORTED_IMAGE: "Use a PNG, JPEG, or WebP image.",
  IMAGE_TOO_LARGE: "The selected image exceeds the supported size.",
  GARMENT_NOT_FOUND: "The selected wardrobe item is unavailable.",
  GPU_UNAVAILABLE: "The try-on service is temporarily unavailable.",
  MODEL_LOAD_FAILED: "The try-on service could not process this request.",
  CUDA_OUT_OF_MEMORY: "The image could not be processed on the available GPU.",
  INFERENCE_TIMEOUT: "Try-on processing timed out.",
  STORAGE_DOWNLOAD_FAILED: "The selected images could not be retrieved securely.",
  STORAGE_UPLOAD_FAILED: "The generated image could not be saved.",
  JOB_LEASE_LOST: "The request was cancelled or expired.",
  WORKER_RESTARTED: "Processing stopped unexpectedly. Please try again.",
  DATABASE_UPDATE_FAILED: "The request could not be updated.",
};
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "METHOD_NOT_ALLOWED" }, 405);

  const body = await readBody(request);
  if (!body) return json({ error: "INVALID_REQUEST" }, 400);
  const supabase = serviceClient();
  if (!supabase) return json({ error: "SERVICE_UNAVAILABLE" }, 503);

  if (isWorkerAction(body.action)) {
    const secret = Deno.env.get("TRY_ON_WORKER_SECRET");
    if (!secret || !constantTimeEqual(request.headers.get("X-Try-On-Worker") ?? "", secret)) {
      return json({ error: "UNAUTHORIZED" }, 401);
    }
    try {
      return await handleWorkerAction(supabase, body);
    } catch {
      return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
    }
  }

  const token = request.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) return json({ error: "UNAUTHORIZED" }, 401);
  const { data: authData, error: authError } = await supabase.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "UNAUTHORIZED" }, 401);

  try {
    switch (body.action) {
      case "create":
        return await createJob(supabase, authData.user.id, body);
      case "upload_intent":
        return await createUploadIntent(supabase, authData.user.id, body);
      case "submit":
        return await submitJob(supabase, authData.user.id, body);
      case "get":
        return await getJob(supabase, authData.user.id, body);
      case "list":
        return await listJobs(supabase, authData.user.id);
      case "cancel":
        return await cancelJob(supabase, authData.user.id, body, false);
      case "delete":
        return await cancelJob(supabase, authData.user.id, body, true);
      case "save":
        return await saveJob(supabase, authData.user.id, body);
      default:
        return json({ error: "INVALID_ACTION" }, 400);
    }
  } catch {
    return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  }
});

async function createJob(
  supabase: SupabaseClient,
  userId: string,
  body: Record<string, unknown>,
): Promise<Response> {
  const garmentId = uuid(body.garment_id);
  const idempotencyKey = uuid(body.idempotency_key);
  if (!garmentId || !idempotencyKey) return json({ error: "INVALID_REQUEST" }, 400);

  const { data: previous, error: previousError } = await supabase
    .from("try_on_jobs")
    .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
    .eq("user_id", userId)
    .eq("idempotency_key", idempotencyKey)
    .is("deleted_at", null)
    .maybeSingle();
  if (previousError) return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  if (previous) {
    if (previous.garment_id !== garmentId) return json({ error: "IDEMPOTENCY_CONFLICT" }, 409);
    return json({
      job: serializeJob(previous),
      upload_path: previous.person_image_path,
      replayed: true,
    });
  }

  const { count: activeCount, error: countError } = await supabase
    .from("try_on_jobs")
    .select("id", { count: "exact", head: true })
    .eq("user_id", userId)
    .in("status", ["awaiting_upload", "queued", "processing"])
    .is("deleted_at", null)
    .gt("expires_at", new Date().toISOString());
  if (countError) return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  if ((activeCount ?? 0) >= 3) return json({ error: "TOO_MANY_ACTIVE_JOBS" }, 429);

  const { data: garment, error: garmentError } = await supabase
    .from("clothing_items")
    .select("id, user_id, photo_path")
    .eq("id", garmentId)
    .eq("user_id", userId)
    .maybeSingle();
  if (garmentError || !garment || !safeOwnedPath(garment.photo_path, userId)) {
    return json({ error: "GARMENT_NOT_FOUND" }, 404);
  }

  const jobId = crypto.randomUUID();
  const abandonedHours = boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168);
  const row = {
    id: jobId,
    user_id: userId,
    garment_id: garmentId,
    person_image_path: `${userId}/${jobId}/person.png`,
    result_image_path: `${userId}/${jobId}/result-pending.png`,
    idempotency_key: idempotencyKey,
    expires_at: new Date(Date.now() + abandonedHours * 60 * 60 * 1000).toISOString(),
  };
  const { data, error } = await supabase
    .from("try_on_jobs")
    .insert(row)
    .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
    .single();
  if (error) {
    if (error.code === "23505") {
      const { data: replay } = await supabase
        .from("try_on_jobs")
        .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
        .eq("user_id", userId)
        .eq("idempotency_key", idempotencyKey)
        .is("deleted_at", null)
        .maybeSingle();
      if (replay?.garment_id === garmentId) {
        return json({
          job: serializeJob(replay),
          upload_path: replay.person_image_path,
          replayed: true,
        });
      }
      return json({ error: "IDEMPOTENCY_CONFLICT" }, 409);
    }
    return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  }
  return json({
    job: serializeJob(data),
    upload_path: data.person_image_path,
    replayed: false,
  }, 201);
}

async function submitJob(supabase: SupabaseClient, userId: string, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  if (!jobId) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error } = await supabase
    .from("try_on_jobs")
    .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
    .eq("id", jobId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .maybeSingle();
  if (error || !job) return json({ error: "JOB_NOT_FOUND" }, 404);
  if (job.status !== "awaiting_upload") return json({ job: serializeJob(job) });
  if (new Date(job.expires_at) <= new Date()) {
    return json({ error: "UPLOAD_INTENT_EXPIRED" }, 409);
  }

  const { error: signError } = await supabase.storage.from(bucket).createSignedUrl(job.person_image_path, 30);
  if (signError) return json({ error: "PERSON_IMAGE_MISSING" }, 409);
  const { data: queued, error: updateError } = await supabase
    .from("try_on_jobs")
    .update({
      status: "queued",
      expires_at: new Date(
        Date.now() +
          boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168) *
            60 * 60 * 1000,
      ).toISOString(),
    })
    .eq("id", jobId)
    .eq("user_id", userId)
    .eq("status", "awaiting_upload")
    .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
    .maybeSingle();
  if (updateError) return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  return json({ job: serializeJob(queued ?? job) }, 202);
}

async function createUploadIntent(
  supabase: SupabaseClient,
  userId: string,
  body: Record<string, unknown>,
): Promise<Response> {
  const jobId = uuid(body.job_id);
  if (!jobId) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error } = await supabase
    .from("try_on_jobs")
    .select("id, garment_id, person_image_path, result_image_path, status, created_at, expires_at")
    .eq("id", jobId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .maybeSingle();
  if (error || !job) return json({ error: "JOB_NOT_FOUND" }, 404);
  if (job.status !== "awaiting_upload" || new Date(job.expires_at) <= new Date()) {
    return json({ error: "UPLOAD_INTENT_EXPIRED" }, 409);
  }
  return json({ job: serializeJob(job), upload_path: job.person_image_path });
}

async function getJob(supabase: SupabaseClient, userId: string, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  if (!jobId) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error } = await supabase
    .from("try_on_jobs")
    .select("id, garment_id, person_image_path, result_image_path, status, error_code, error_message, attempts, created_at, started_at, completed_at, expires_at, saved_at")
    .eq("id", jobId)
    .eq("user_id", userId)
    .is("deleted_at", null)
    .maybeSingle();
  if (error || !job) return json({ error: "JOB_NOT_FOUND" }, 404);
  if (job.status !== "completed" || job.saved_at || new Date(job.expires_at) <= new Date()) {
    return json({ job: serializeJob(job) });
  }
  const { data: signed, error: signError } = await supabase.storage
    .from(bucket)
    .createSignedUrl(job.result_image_path, 300);
  if (signError) return json({ error: "RESULT_UNAVAILABLE" }, 503);
  return json({ job: { ...serializeJob(job), result_url: signed.signedUrl } });
}

async function listJobs(supabase: SupabaseClient, userId: string): Promise<Response> {
  const { data, error } = await supabase
    .from("try_on_jobs")
    .select("id, garment_id, person_image_path, result_image_path, status, error_code, error_message, attempts, created_at, started_at, completed_at, expires_at, saved_at")
    .eq("user_id", userId)
    .is("deleted_at", null)
    .order("created_at", { ascending: false })
    .limit(50);
  if (error) return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  return json({ jobs: (data ?? []).map(serializeJob) });
}

async function saveJob(supabase: SupabaseClient, userId: string, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  if (!jobId) return json({ error: "INVALID_REQUEST" }, 400);
  const { data, error } = await supabase
    .from("try_on_jobs")
    .update({ saved_at: new Date().toISOString() })
    .eq("id", jobId)
    .eq("user_id", userId)
    .eq("status", "completed")
    .is("deleted_at", null)
    .gt("expires_at", new Date().toISOString())
    .select("id, status, created_at, completed_at, expires_at, saved_at")
    .maybeSingle();
  if (error || !data) return json({ error: "JOB_NOT_FOUND" }, 404);
  return json({ job: serializeJob(data) });
}

async function cancelJob(
  supabase: SupabaseClient,
  userId: string,
  body: Record<string, unknown>,
  deleting: boolean,
): Promise<Response> {
  const jobId = uuid(body.job_id);
  if (!jobId) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error } = await supabase
    .from("try_on_jobs")
    .select("id, person_image_path, result_image_path, status, worker_lease_until, deleted_at")
    .eq("id", jobId)
    .eq("user_id", userId)
    .maybeSingle();
  if (error || !job || (!deleting && job.deleted_at !== null)) {
    return json({ error: "JOB_NOT_FOUND" }, 404);
  }
  if (!deleting && ["completed", "failed", "cancelled", "expired"].includes(job.status)) {
    return json({ error: "JOB_NOT_CANCELLABLE" }, 409);
  }
  const deletedAt = deleting ? new Date().toISOString() : null;
  const { error: updateError } = await supabase
    .from("try_on_jobs")
    .update({
      status: job.status === "completed" || job.status === "failed" ? job.status : "cancelled",
      cancel_requested_at: new Date().toISOString(),
      worker_id: null,
      worker_lease_token: null,
      worker_lease_until: null,
      deleted_at: deletedAt,
      expires_at: new Date(
        Date.now() +
          boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168) *
            60 * 60 * 1000,
      ).toISOString(),
    })
    .eq("id", jobId)
    .eq("user_id", userId);
  if (updateError) return json({ error: "TRY_ON_REQUEST_FAILED" }, 500);
  const { error: removeError } = await removeJobMedia(
    supabase,
    userId,
    jobId,
    job.person_image_path,
  );
  if (removeError) return json({ error: "MEDIA_CLEANUP_FAILED" }, 503);
  return json({ job_id: jobId, status: deleting ? "deleted" : "cancelled" });
}

async function handleWorkerAction(supabase: SupabaseClient, body: Record<string, unknown>): Promise<Response> {
  switch (body.action) {
    case "claim":
      return await claimJob(supabase, body);
    case "prepare_upload":
      return await prepareResultUpload(supabase, body);
    case "heartbeat":
      return await heartbeat(supabase, body);
    case "complete":
      return await completeJob(supabase, body);
    case "fail":
      return await failJob(supabase, body);
    case "cleanup":
      return await cleanupJobs(supabase);
    default:
      return json({ error: "INVALID_ACTION" }, 400);
  }
}

async function claimJob(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
): Promise<Response> {
  const workerId = typeof body.worker_id === "string" && body.worker_id.length <= 80
    ? body.worker_id
    : "worker";
  const leaseSeconds = boundedInteger(body.lease_seconds, 240, 60, 600);
  const maxAttempts = boundedInteger(body.max_attempts, 3, 1, 5);
  const { data, error } = await supabase.rpc("claim_try_on_job", {
    p_worker_id: workerId,
    p_lease_seconds: leaseSeconds,
    p_max_attempts: maxAttempts,
    p_abandoned_retention_hours: boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168),
  });
  if (error) return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
  const row = data?.[0];
  if (!row) return json({ job: null });
  const { data: garment, error: garmentError } = await supabase
    .from("clothing_items")
    .select("photo_path")
    .eq("id", row.garment_id)
    .eq("user_id", row.user_id)
    .maybeSingle();
  if (garmentError || !row.garment_id || !garment || !safeOwnedPath(garment.photo_path, row.user_id)) {
    await supabase.rpc("fail_try_on_job", {
      p_job_id: row.id,
      p_lease_token: row.worker_lease_token,
      p_error_code: "GARMENT_NOT_FOUND",
      p_error_message: safeMessages.GARMENT_NOT_FOUND,
      p_max_attempts: maxAttempts,
      p_abandoned_retention_hours: boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168),
    });
    return json({ error: "GARMENT_NOT_FOUND" }, 409);
  }
  const person = await supabase.storage.from(bucket).createSignedUrl(row.person_image_path, 300);
  const cloth = await supabase.storage.from("wardrobe-media").createSignedUrl(garment.photo_path, 300);
  if (person.error || cloth.error) {
    return json({ error: "STORAGE_UPLOAD_FAILED" }, 503);
  }
  return json({
    job: {
      id: row.id,
      lease_token: row.worker_lease_token,
      lease_seconds: leaseSeconds,
      attempts: row.attempts,
      queue_wait_seconds: Math.max(0, (Date.now() - new Date(row.created_at).getTime()) / 1000),
      person_image_path: row.person_image_path,
      garment_image_path: garment.photo_path,
      result_image_path: row.result_image_path,
      person_image_url: person.data.signedUrl,
      garment_image_url: cloth.data.signedUrl,
    },
  });
}

async function prepareResultUpload(
  supabase: SupabaseClient,
  body: Record<string, unknown>,
): Promise<Response> {
  const jobId = uuid(body.job_id);
  const leaseToken = uuid(body.lease_token);
  if (!jobId || !leaseToken) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error: queryError } = await supabase
    .from("try_on_jobs")
    .select("result_image_path")
    .eq("id", jobId)
    .eq("status", "processing")
    .eq("worker_lease_token", leaseToken)
    .gt("worker_lease_until", new Date().toISOString())
    .is("cancel_requested_at", null)
    .is("deleted_at", null)
    .maybeSingle();
  if (queryError) return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
  if (!job) return json({ error: "JOB_LEASE_LOST" }, 409);

  const { data, error } = await supabase.storage
    .from(bucket)
    .createSignedUploadUrl(job.result_image_path, { upsert: false });
  if (error) return json({ error: "STORAGE_UPLOAD_FAILED" }, 503);
  return json({
    result_image_path: job.result_image_path,
    result_upload_url: data.signedUrl,
  });
}

async function heartbeat(supabase: SupabaseClient, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  const leaseToken = uuid(body.lease_token);
  if (!jobId || !leaseToken) return json({ error: "INVALID_REQUEST" }, 400);
  const { data, error } = await supabase.rpc("heartbeat_try_on_job", {
    p_job_id: jobId,
    p_lease_token: leaseToken,
    p_lease_seconds: boundedInteger(body.lease_seconds, 240, 60, 600),
    p_abandoned_retention_hours: boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168),
  });
  if (error) return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
  return json({ active: data === true });
}

async function completeJob(supabase: SupabaseClient, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  const leaseToken = uuid(body.lease_token);
  if (!jobId || !leaseToken) return json({ error: "INVALID_REQUEST" }, 400);
  const { data: job, error: queryError } = await supabase
    .from("try_on_jobs")
    .select("person_image_path, result_image_path, status, worker_lease_token, completed_lease_token")
    .eq("id", jobId)
    .maybeSingle();
  if (
    queryError ||
    !job ||
    !(
      (job.status === "processing" && job.worker_lease_token === leaseToken) ||
      (job.status === "completed" && job.completed_lease_token === leaseToken)
    )
  ) return json({ error: "JOB_LEASE_LOST" }, 409);
  const { error: resultError } = await supabase.storage
    .from(bucket)
    .createSignedUrl(job.result_image_path, 60);
  if (resultError) return json({ error: "STORAGE_UPLOAD_FAILED" }, 503);
  const { data, error } = await supabase.rpc("complete_try_on_job", {
    p_job_id: jobId,
    p_lease_token: leaseToken,
    p_retention_days: boundedEnvInteger("TRY_ON_RESULT_RETENTION_DAYS", 30, 1, 365),
  });
  if (error || data !== true) return json({ error: "JOB_LEASE_LOST" }, 409);
  const { error: inputRemoveError } = await supabase.storage
    .from(bucket)
    .remove([job.person_image_path]);
  if (!inputRemoveError) {
    await supabase
      .from("try_on_jobs")
      .update({ person_deleted_at: new Date().toISOString() })
      .eq("id", jobId)
      .is("person_deleted_at", null);
  }
  return json({
    status: "completed",
    input_cleanup_pending: Boolean(inputRemoveError),
  });
}

async function failJob(supabase: SupabaseClient, body: Record<string, unknown>): Promise<Response> {
  const jobId = uuid(body.job_id);
  const leaseToken = uuid(body.lease_token);
  const code = typeof body.error_code === "string" ? body.error_code : "";
  if (!jobId || !leaseToken || !allowedErrors.has(code)) return json({ error: "INVALID_REQUEST" }, 400);
  const { data, error } = await supabase.rpc("fail_try_on_job", {
    p_job_id: jobId,
    p_lease_token: leaseToken,
    p_error_code: code,
    p_error_message: safeMessages[code],
    p_max_attempts: boundedInteger(body.max_attempts, 3, 1, 5),
    p_abandoned_retention_hours: boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168),
  });
  if (error) return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
  return json({ status: data ?? "lease_lost" });
}

async function cleanupJobs(supabase: SupabaseClient): Promise<Response> {
  const now = new Date();
  const abandonedHours = boundedEnvInteger("TRY_ON_ABANDONED_RETENTION_HOURS", 24, 1, 168);
  const deletedCutoff = new Date(now.getTime() - abandonedHours * 60 * 60 * 1000).toISOString();
  const { data: deleted, error: deletedError } = await supabase
    .from("try_on_jobs")
    .select("id, user_id, person_image_path, status, worker_lease_until")
    .not("deleted_at", "is", null)
    .lt("deleted_at", deletedCutoff)
    .limit(100);
  const { data: expired, error: expiredError } = await supabase
    .from("try_on_jobs")
    .select("id, user_id, person_image_path, status, worker_lease_until")
    .is("deleted_at", null)
    .is("saved_at", null)
    .lte("expires_at", now.toISOString())
    .limit(100);
  const { data: pendingInputs, error: inputError } = await supabase
    .from("try_on_jobs")
    .select("id, person_image_path")
    .eq("status", "completed")
    .is("person_deleted_at", null)
    .is("deleted_at", null)
    .limit(100);
  if (deletedError || expiredError || inputError) {
    return json({ error: "DATABASE_UPDATE_FAILED" }, 503);
  }
  let cleanupFailures = 0;
  for (const row of pendingInputs ?? []) {
    const { error: storageError } = await supabase.storage
      .from(bucket)
      .remove([row.person_image_path]);
    if (storageError) {
      cleanupFailures += 1;
      continue;
    }
    const { error: updateError } = await supabase
      .from("try_on_jobs")
      .update({ person_deleted_at: now.toISOString() })
      .eq("id", row.id)
      .is("person_deleted_at", null);
    if (updateError) cleanupFailures += 1;
  }
  const rows = new Map([...(deleted ?? []), ...(expired ?? [])].map((row) => [row.id, row]));
  let removed = 0;
  for (const row of rows.values()) {
    if (
      row.status === "processing" &&
      typeof row.worker_lease_until === "string" &&
      new Date(row.worker_lease_until) > now
    ) continue;
    const { error: storageError } = await removeJobMedia(
      supabase,
      row.user_id,
      row.id,
      row.person_image_path,
    );
    if (storageError) {
      cleanupFailures += 1;
      continue;
    }
    const { error: deleteError } = await supabase.from("try_on_jobs").delete().eq("id", row.id);
    if (deleteError) cleanupFailures += 1;
    else removed += 1;
  }
  return json({
    removed,
    cleanup_failures: cleanupFailures,
  }, cleanupFailures === 0 ? 200 : 503);
}

async function removeJobMedia(
  supabase: SupabaseClient,
  userId: string,
  jobId: string,
  personPath: string,
): Promise<{ error: unknown | null }> {
  const prefix = `${userId}/${jobId}`;
  const { data, error: listError } = await supabase.storage.from(bucket).list(prefix, { limit: 100 });
  if (listError) return { error: listError };
  const paths = [personPath, ...(data ?? []).map((entry) => `${prefix}/${entry.name}`)];
  const { error } = await supabase.storage.from(bucket).remove([...new Set(paths)]);
  return { error };
}

function serviceClient(): SupabaseClient | null {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return null;
  return createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });
}

function safeOwnedPath(value: unknown, userId: string): value is string {
  if (typeof value !== "string" || value.length > 512 || value.includes("\\")) {
    return false;
  }
  const [ownerId, objectName, ...extraSegments] = value.split("/");
  return ownerId === userId &&
    extraSegments.length === 0 &&
    objectName !== undefined &&
    /^[A-Za-z0-9_.-]{1,255}$/.test(objectName) &&
    objectName !== "." &&
    objectName !== "..";
}

function serializeJob(job: Record<string, unknown>): Record<string, unknown> {
  const expiresAt = typeof job.expires_at === "string"
    ? new Date(job.expires_at)
    : null;
  const expired = expiresAt !== null &&
    expiresAt <= new Date() &&
    (job.saved_at === null || job.saved_at === undefined) &&
    job.status !== "processing";
  return {
    id: job.id,
    garment_id: job.garment_id,
    status: expired ? "expired" : job.status,
    error_code: job.error_code,
    error_message: job.error_message,
    attempts: job.attempts,
    created_at: job.created_at,
    started_at: job.started_at,
    completed_at: job.completed_at,
    expires_at: job.expires_at,
    saved_at: job.saved_at,
  };
}

function isWorkerAction(action: unknown): boolean {
  return typeof action === "string" &&
    ["claim", "prepare_upload", "heartbeat", "complete", "fail", "cleanup"].includes(action);
}

function uuid(value: unknown): string | null {
  return typeof value === "string" &&
      /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value)
    ? value
    : null;
}

function boundedEnvInteger(name: string, fallback: number, minimum: number, maximum: number): number {
  const value = Number(Deno.env.get(name) ?? fallback);
  if (!Number.isInteger(value) || value < minimum || value > maximum) {
    throw new Error("Invalid service configuration.");
  }
  return value;
}

function boundedInteger(value: unknown, fallback: number, minimum: number, maximum: number): number {
  const result = value === undefined ? fallback : Number(value);
  if (!Number.isInteger(result) || result < minimum || result > maximum) {
    throw new Error("Invalid service configuration.");
  }
  return result;
}

function constantTimeEqual(left: string, right: string): boolean {
  let difference = left.length ^ right.length;
  const max = Math.max(left.length, right.length);
  for (let index = 0; index < max; index += 1) {
    difference |= (left.charCodeAt(index) || 0) ^ (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}

async function readBody(request: Request): Promise<Record<string, unknown> | null> {
  const contentLength = request.headers.get("content-length");
  if (
    contentLength !== null &&
    (!/^\d+$/.test(contentLength) || Number(contentLength) > 8192)
  ) return null;
  const reader = request.body?.getReader();
  if (!reader) return null;
  const chunks: Uint8Array[] = [];
  let totalBytes = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      totalBytes += value.byteLength;
      if (totalBytes > 8192) {
        await reader.cancel();
        return null;
      }
      chunks.push(value);
    }
    const bytes = new Uint8Array(totalBytes);
    let offset = 0;
    for (const chunk of chunks) {
      bytes.set(chunk, offset);
      offset += chunk.byteLength;
    }
    const text = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
    const value: unknown = JSON.parse(text);
    return value !== null && typeof value === "object" && !Array.isArray(value)
      ? value as Record<string, unknown>
      : null;
  } catch {
    return null;
  } finally {
    reader.releaseLock();
  }
}

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}
