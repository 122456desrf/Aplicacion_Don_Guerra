import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    })

  if (req.method !== 'POST') return json({ error: 'Método no permitido' }, 405)

  const authorization = req.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) {
    return json({ error: 'Sesión no válida' }, 401)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

  // Cliente con la sesión del usuario: valida el JWT que invocó la función.
  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  })

  // Cliente privilegiado: solo se utiliza dentro del servidor.
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: userData, error: userError } = await userClient.auth.getUser()
  if (userError || !userData.user) return json({ error: 'No autorizado' }, 401)

  const { data: callerProfile, error: callerError } = await adminClient
    .from('perfiles')
    .select('rol')
    .eq('id', userData.user.id)
    .maybeSingle()

  if (callerError || callerProfile?.rol !== 'admin') {
    return json({ error: 'Solo un administrador puede eliminar cuentas' }, 403)
  }

  let body: { userId?: string }
  try {
    body = await req.json()
  } catch {
    return json({ error: 'Solicitud inválida' }, 400)
  }

  const targetId = body.userId
  if (!targetId || typeof targetId !== 'string') {
    return json({ error: 'Falta el identificador del usuario' }, 400)
  }
  if (targetId === userData.user.id) {
    return json({ error: 'No puedes eliminar tu propia cuenta' }, 400)
  }

  const { data: targetProfile, error: targetError } = await adminClient
    .from('perfiles')
    .select('rol')
    .eq('id', targetId)
    .maybeSingle()

  if (targetError) return json({ error: 'No se pudo consultar el usuario' }, 500)
  if (!targetProfile) return json({ error: 'El usuario no existe' }, 404)
  if (targetProfile.rol === 'admin') {
    return json({ error: 'No está permitido eliminar otra cuenta administradora' }, 403)
  }
  if (!['cliente', 'artesano'].includes(targetProfile.rol)) {
    return json({ error: 'Rol no permitido' }, 400)
  }

  // profiles.id tiene ON DELETE CASCADE, así que también elimina el perfil.
  const { error: deleteError } = await adminClient.auth.admin.deleteUser(targetId)
  if (deleteError) return json({ error: deleteError.message }, 500)

  return json({ success: true })
})
