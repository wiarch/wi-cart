<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function google(Request $request): JsonResponse
    {
        $data = $request->validate([
            'id_token' => ['required', 'string'],
            'device_name' => ['nullable', 'string', 'max:255'],
        ]);

        $claims = $this->verifyGoogleIdToken($data['id_token']);
        $audiences = config('services.google.client_ids', []);
        $aud = $claims['aud'] ?? null;
        // Some tokens include azp (authorized party) for the web client.
        $azp = $claims['azp'] ?? null;
        $validAud = in_array($aud, $audiences, true) || in_array($azp, $audiences, true);
        $validIss = in_array($claims['iss'] ?? null, ['accounts.google.com', 'https://accounts.google.com'], true);
        $verified = filter_var($claims['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);

        if (! $validAud || ! $validIss || ! $verified || empty($claims['sub']) || empty($claims['email'])) {
            report(new \RuntimeException('Google id_token rejected: '.json_encode([
                'aud' => $aud,
                'azp' => $azp,
                'iss' => $claims['iss'] ?? null,
                'email_verified' => $claims['email_verified'] ?? null,
                'has_sub' => ! empty($claims['sub']),
                'has_email' => ! empty($claims['email']),
                'accepted' => $audiences,
            ])));
            throw ValidationException::withMessages([
                'id_token' => ['Token de Google inválido.'],
            ]);
        }

        $email = $claims['email'];
        $user = User::where('google_id', $claims['sub'])->first()
            ?? User::where('email', $email)->first()
            ?? new User();

        $user->google_id = $claims['sub'];
        $user->email = $email;
        $user->name = $claims['name'] ?? $user->name ?? Str::before($email, '@');
        $user->avatar_url = $claims['picture'] ?? $user->avatar_url;
        $user->email_verified_at ??= now();
        $user->username ??= $this->uniqueUsername(Str::before($email, '@'));
        // Google users never log in with a password; random value keeps the NOT NULL column satisfied.
        $user->password ??= Str::random(64);
        $user->save();

        $token = $user->createToken($data['device_name'] ?? 'mobile')->plainTextToken;

        return response()->json([
            'user' => $user,
            'token' => $token,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['ok' => true]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json(['user' => $request->user()]);
    }

    private function uniqueUsername(string $seed): string
    {
        $base = Str::of($seed)->lower()->ascii()->replaceMatches('/[^a-z0-9_]/', '')->limit(20, '')->toString();
        if (strlen($base) < 3) {
            $base = 'user';
        }

        $candidate = $base;
        while (User::where('username', $candidate)->exists()) {
            $candidate = $base.random_int(1000, 99999999);
        }

        return $candidate;
    }

    /**
     * Verify Google ID token via tokeninfo. Prefer POST body to avoid URL length limits.
     *
     * @return array<string, mixed>
     */
    private function verifyGoogleIdToken(string $idToken): array
    {
        // Google's tokeninfo accepts id_token as query param; long JWTs can break GET.
        // Try POST form first, then GET as fallback.
        $response = Http::asForm()
            ->timeout(10)
            ->post('https://oauth2.googleapis.com/tokeninfo', [
                'id_token' => $idToken,
            ]);

        if (! $response->ok()) {
            $response = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                'id_token' => $idToken,
            ]);
        }

        if (! $response->ok()) {
            return [];
        }

        $json = $response->json();

        return is_array($json) ? $json : [];
    }
}
