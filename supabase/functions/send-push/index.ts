import { GoogleAuth } from 'npm:google-auth-library@9.14.2';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-webhook-secret',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 });

  const expectedSecret = Deno.env.get('PUSH_WEBHOOK_SECRET');
  if (!expectedSecret || req.headers.get('x-webhook-secret') !== expectedSecret) {
    return new Response('Unauthorized', { status: 401 });
  }

  try {
    // Supabase Database Webhook entrega { type, table, schema, record, old_record }.
    const payload = await req.json();
    const record = payload.record;
    if (!record?.id || !record?.usuario_id) {
      return new Response('Missing notification record', { status: 400 });
    }

    const serviceRole = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const projectId = Deno.env.get('FIREBASE_PROJECT_ID');
    const serviceAccountRaw = Deno.env.get('FIREBASE_SERVICE_ACCOUNT_JSON');
    if (!serviceRole || !supabaseUrl || !projectId || !serviceAccountRaw) {
      throw new Error('Faltan secretos de Supabase o Firebase.');
    }

    const supabase = createClient(supabaseUrl, serviceRole);
    const { data: devices, error } = await supabase
      .from('dispositivos_push')
      .select('token')
      .eq('usuario_id', record.usuario_id);
    if (error) throw error;
    if (!devices?.length) return new Response(JSON.stringify({ sent: 0, reason: 'no_devices' }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });

    const serviceAccount = JSON.parse(serviceAccountRaw);
    const auth = new GoogleAuth({
      credentials: serviceAccount,
      scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
    });
    const client = await auth.getClient();
    const tokenResult = await client.getAccessToken();
    const accessToken = typeof tokenResult === 'string' ? tokenResult : tokenResult?.token;
    if (!accessToken) throw new Error('No se pudo obtener el token de acceso de Firebase.');

    let sent = 0;
    const invalidTokens: string[] = [];
    for (const device of devices) {
      const response = await fetch(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          message: {
            token: device.token,
            notification: { title: record.titulo, body: record.mensaje },
            data: {
              notificationId: String(record.id),
              type: String(record.tipo ?? 'general'),
              referenceId: String(record.referencia_id ?? ''),
            },
            android: { priority: 'HIGH', notification: { channel_id: 'don_guerra_pedidos' } },
          },
        }),
      });
      if (response.ok) {
        sent++;
      } else {
        const body = await response.text();
        // Tokens inválidos/retirados se limpian; otros errores quedan registrados en logs.
        if (body.includes('UNREGISTERED')) invalidTokens.push(device.token);
        console.error('FCM send error:', response.status, body);
      }
    }

    if (invalidTokens.length) {
      await supabase.from('dispositivos_push').delete().in('token', invalidTokens);
    }

    return new Response(JSON.stringify({ sent, attempted: devices.length }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (error) {
    console.error(error);
    return new Response(JSON.stringify({ error: error instanceof Error ? error.message : 'Error interno' }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
