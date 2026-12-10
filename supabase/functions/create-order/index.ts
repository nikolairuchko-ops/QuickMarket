import { createClient } from "npm:@supabase/supabase-js@2.95.0";

const allowedOrigins = (Deno.env.get("QUICKMARKET_ALLOWED_ORIGINS") ?? "https://quickmarket.app")
  .split(",").map((value) => value.trim()).filter(Boolean);

function headersFor(origin: string | null): Headers {
  const headers = new Headers({
    "Access-Control-Allow-Headers": "authorization, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
    "Content-Type": "application/json",
  });
  if (origin && allowedOrigins.includes(origin)) headers.set("Access-Control-Allow-Origin", origin);
  return headers;
}

function json(body: unknown, status = 200, origin: string | null = null) {
  return new Response(JSON.stringify(body), { status, headers: headersFor(origin) });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin");
  if (origin && !allowedOrigins.includes(origin)) return json({ error: "Origin not allowed" }, 403, null);
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: headersFor(origin) });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405, origin);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401, origin);

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const publishableKeysRaw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
    if (!url || !publishableKeysRaw) return json({ error: "Server configuration incomplete" }, 500, origin);

    // SUPABASE_PUBLISHABLE_KEYS is a JSON map; the "default" value is the key itself.
    const publishableKeys = JSON.parse(publishableKeysRaw);
    const publishableKey = publishableKeys.default;
    if (typeof publishableKey !== "string" || !publishableKey) {
      return json({ error: "Publishable key is unavailable" }, 500, origin);
    }

    const supabase = createClient(url, publishableKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const token = authHeader.slice("Bearer ".length);
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) return json({ error: "Invalid session" }, 401, origin);

    const body = await req.json().catch(() => null);
    if (!body || typeof body.productId !== "string") return json({ error: "productId is required" }, 400, origin);
    const quantity = body.quantity === undefined ? 1 : Number(body.quantity);
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
      return json({ error: "quantity must be an integer from 1 to 20" }, 400, origin);
    }

    const { data: orderId, error } = await supabase.schema("private").rpc("create_marketplace_order", {
      p_product_id: body.productId,
      p_quantity: quantity,
    });
    if (error) return json({ error: "Could not create order", code: error.code ?? "ORDER_FAILED" }, 400, origin);
    return json({ orderId }, 201, origin);
  } catch {
    return json({ error: "Invalid request" }, 400, origin);
  }
});
