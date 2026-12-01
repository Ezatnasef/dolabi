import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { hasRecentAuthentication } from "./auth.ts";

const buckets = ["wardrobe-media", "try-on-media"];
const pageSize = 100;
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json({ error: "Method not allowed." }, 405);
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) return json({ error: "Unauthorized." }, 401);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceRoleKey) {
    return json({ error: "Account deletion is not configured." }, 503);
  }

  try {
    const supabase = createClient(url, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: userResult, error: userError } = await supabase.auth.getUser(
      token,
    );
    const user = userResult.user;
    if (userError || !user) return json({ error: "Unauthorized." }, 401);
    if (!hasRecentAuthentication(token, user.id)) {
      return json({ error: "Recent authentication is required." }, 401);
    }

    for (const bucket of buckets) {
      const objectPaths = await listOwnedObjectPaths(supabase, user.id, bucket);
      for (let offset = 0; offset < objectPaths.length; offset += pageSize) {
        const { error } = await supabase.storage
          .from(bucket)
          .remove(objectPaths.slice(offset, offset + pageSize));
        if (error) throw new Error("Owned media cleanup failed.");
      }
    }

    const { error: deleteError } = await supabase.auth.admin.deleteUser(
      user.id,
      false,
    );
    if (deleteError) throw new Error("Authentication account deletion failed.");
    return json({ deleted: true });
  } catch {
    return json({
      error: "Account deletion could not be completed. Please retry.",
    }, 500);
  }
});

async function listOwnedObjectPaths(
  supabase: ReturnType<typeof createClient>,
  userId: string,
  bucket: string,
): Promise<string[]> {
  const paths: string[] = [];
  const directories = [userId];
  const visited = new Set<string>();

  while (directories.length > 0) {
    const prefix = directories.pop()!;
    if (visited.has(prefix)) throw new Error("Invalid storage directory tree.");
    visited.add(prefix);

    for (let offset = 0; ; offset += pageSize) {
      const { data, error } = await supabase.storage.from(bucket).list(prefix, {
        limit: pageSize,
        offset,
        sortBy: { column: "name", order: "asc" },
      });
      if (error) throw new Error("Owned media listing failed.");

      const entries = data ?? [];
      for (const entry of entries) {
        if (
          !entry.name ||
          entry.name === "." ||
          entry.name === ".." ||
          entry.name.includes("/")
        ) {
          throw new Error("Invalid storage object name.");
        }
        const objectPath = `${prefix}/${entry.name}`;
        if (entry.id === null) {
          directories.push(objectPath);
        } else {
          paths.push(objectPath);
        }
      }
      if (entries.length < pageSize) break;
    }
  }
  return paths;
}

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
