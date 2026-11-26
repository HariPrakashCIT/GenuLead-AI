// Authenticated session summary only. The model never receives raw telemetry.
const json = (value: unknown, status = 200) => new Response(JSON.stringify(value), {
  status, headers: {'content-type': 'application/json'},
});

Deno.serve(async (request) => {
  if (request.method !== 'POST') return json({error: 'POST required'}, 405);
  const token = request.headers.get('authorization');
  if (!token?.startsWith('Bearer ')) return json({error: 'Sign in first'}, 401);
  try {
    const input = await request.text();
    if (input.length > 4096) return json({error: 'Summary too large'}, 413);
    const sessionId = JSON.parse(input)?.summary?.session_id;
    if (typeof sessionId !== 'string' || !/^[0-9a-f-]{36}$/i.test(sessionId)) {
      return json({error: 'Invalid session'}, 400);
    }
    const url = Deno.env.get('SUPABASE_URL')!;
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const headers = {apikey: anonKey, authorization: token};
    const user = await fetch(`${url}/auth/v1/user`, {headers});
    if (!user.ok) return json({error: 'Sign in again'}, 401);
    const response = await fetch(`${url}/rest/v1/sessions?id=eq.${encodeURIComponent(sessionId)}&select=step_count,sample_count,max_knee_angle,angle_variability,avg_heel_forefoot_ratio,started_at,ended_at`, {headers});
    if (!response.ok) return json({error: 'Session unavailable'}, 503);
    const rows = await response.json();
    if (rows.length !== 1) return json({error: 'Session not found'}, 404);
    const s = rows[0];
    const tips = [
      'Check sensor placement and compare walks under similar conditions.',
      ...(s.avg_heel_forefoot_ratio > 2 ? ['Heel readings exceeded forefoot readings. Check the sensor fit and discuss ongoing discomfort with a physiotherapist.'] : []),
      ...(s.angle_variability > 15 ? ['Knee motion varied during this walk. Sensor movement may also affect this measure.'] : []),
      'Stop if walking causes pain; discuss persistent symptoms with a doctor or physiotherapist.',
    ];
    const key = Deno.env.get('GEMINI_API_KEY');
    if (!key) return json({tips, source: 'rules'});
    try {
      const ai = await fetch('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent', {
        method: 'POST', signal: AbortSignal.timeout(10000),
        headers: {'content-type': 'application/json', 'x-goog-api-key': key},
        body: JSON.stringify({
          systemInstruction: {parts: [{text: 'Give 2-4 concise walking-awareness tips in JSON {"tips":[...]}. This is not a diagnosis. Do not claim OA probability, ligament damage, causes of pain, or prescribe treatment. Mention measurement limits and a clinician for persistent pain.'}]},
          contents: [{parts: [{text: JSON.stringify({step_count:s.step_count,sample_count:s.sample_count,max_knee_angle:s.max_knee_angle,angle_variability:s.angle_variability,avg_heel_forefoot_ratio:s.avg_heel_forefoot_ratio})}]}],
          generationConfig: {responseMimeType: 'application/json'},
        }),
      });
      if (ai.ok) {
        const data = await ai.json();
        const parsed = JSON.parse(data.candidates?.[0]?.content?.parts?.[0]?.text ?? '{}');
        const valid = parsed.tips?.filter((tip: unknown) => typeof tip === 'string' && tip.length < 500).slice(0, 4);
        if (valid?.length) return json({tips: valid, source: 'online'});
      }
    } catch { /* Deterministic fallback. */ }
    return json({tips, source: 'rules'});
  } catch { return json({error: 'Invalid request'}, 400); }
});
