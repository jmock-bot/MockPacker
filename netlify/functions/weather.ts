/**
 * GET /api/weather?lat=…&lon=…&start=YYYY-MM-DD&end=YYYY-MM-DD
 * Header: Authorization: Bearer <Supabase access token>.
 *
 * Optional authenticated weather proxy; web normally uses Open-Meteo directly.
 * A native client must clamp forecast ranges to the provider's available window
 * and treat unknown days honestly. No credential or private cache exposure.
 */
import { authenticateRequest } from './_supabaseAuth';
import { makeWeatherHandler } from './_weatherProxy';

export default makeWeatherHandler(authenticateRequest);
