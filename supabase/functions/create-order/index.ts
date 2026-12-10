import { createClient } from "npm:@supabase/supabase-js@2.95.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("QUICKMARKET_ALLOWED_ORIGIN") ?? "https://quickmarket.app",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const publishableKeysRaw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
    if (!url || !publishableKeysRaw) return json({ error: "Server configuration incomplete" }, 500);

    const publishableKeys = JSON.parse(publishableKeysRaw);
    const publishableEnvName = publishableKeys.default;
    const publishableKey = publishableEnvName ? Deno.env.get(publishableEnvName) : undefined;
    if (!publishableKey) return json({ error: "Publishable key is unavailable" }, 500);

    // The user's JWT is forwarded so Postgres applies that user's RLS policies.
    const supabase = createClient(url, publishableKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const token = authHeader.slice("Bearer ".length);
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) return json({ error: "Invalid session" }, 401);

    const body = await req.json().catch(() => null);
    if (!body || typeof body.productId !== "string") {
      return json({ error: "productId is required" }, 400);
    }
    const quantity = body.quantity === undefined ? 1 : Number(body.quantity);
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
      return json({ error: "quantity must be an integer from 1 to 20" }, 400);
    }

    const { data: orderId, error } = await supabase.rpc("create_marketplace_order", {
      p_product_id: body.productId,
      p_quantity: quantity,
    });
    if (error) {
      return json({ error: "Could not create order", code: error.code ?? "ORDER_FAILED" }, 400);
    }

    return json({ orderId }, 201);
  } catch {
    return json({ error: "Invalid request" }, 400);
  }
});
