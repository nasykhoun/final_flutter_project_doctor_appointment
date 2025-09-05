<?php

namespace App\Http\Controllers;

use App\Models\Appointments;
use App\Models\User;
use App\Models\Doctor;
use App\Models\UserDetails;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;

class UsersController extends Controller
{
    /**
     * Display a listing of the resource.
     *
     * @return \Illuminate\Http\Response
     */
    public function index()
    {
        $user = Auth::user();
        $doctor = User::where('type', 'doctor')->get();
        $details = $user ? $user->user_details : null;
        $doctorData = Doctor::all();

        // this is the date format without leading zeros
        $date = now()->format('n/j/Y');

        // make this appointment filter only status is "upcoming"
        $appointment = Appointments::where('status', 'upcoming')->where('date', $date)->first();

        // collect user data and all doctor details
        foreach ($doctorData as $data) {
            foreach ($doctor as $info) {
                if ($data['doc_id'] == $info['id']) {
                    $data['doctor_name'] = $info['name'];
                    $data['doctor_profile'] = $info['profile_photo_url'] ?? null;
                    if (isset($appointment) && $appointment['doc_id'] == $info['id']) {
                        $data['appointments'] = $appointment;
                    }
                }
            }
        }

        $result = $user ? $user->toArray() : [];
        $result['doctor'] = $doctorData;
        $result['details'] = $details;

        return response()->json($result, 200);
    }

    /**
     * Login.
     *
     * @return \Illuminate\Http\Response
     */
    public function login(Request $request)
    {
        Log::info('LOGIN_PAYLOAD_all', $request->all());
        Log::info('LOGIN_PAYLOAD_raw', [$request->getContent()]);

        $validator = Validator::make($request->all(), [
            'email' => 'required|email',
            'password' => 'required',
        ]);

        if ($validator->fails()) {
            // if it's an AJAX/API request, return JSON errors
            if ($request->wantsJson()) {
                return response()->json([
                    'message' => 'validation_failed',
                    'errors' => $validator->errors()
                ], 422);
            }
            // otherwise redirect back with errors
            return redirect()->back()->withErrors($validator)->withInput();
        }

        $user = User::where('email', $request->email)->first();

        if (!$user || !Hash::check($request->password, $user->password)) {
            if ($request->wantsJson()) {
                return response()->json(['message' => 'Invalid credentials'], 401);
            }
            return redirect()->back()->withErrors(['email' => 'These credentials do not match our records.']);
        }

        // Success: create token for API clients
        $token = $user->createToken('mobile')->plainTextToken;

        // If the client expects JSON (mobile / API), return JSON with token + user
        if ($request->wantsJson()) {
            return response()->json([
                'token' => $token,
                'user' => $user,
                'role' => $user->type,
            ], 200);
        }

        // Otherwise, log user in using the web guard (session) and redirect to dashboard
        Auth::login($user); // set the session
        return redirect()->intended('/dashboard');
    }


    /**
     * Register.
     *
     * @return \Illuminate\Http\Response
     */
    public function register(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'required|string',
            'email' => 'required|email|unique:users,email',
            'password' => 'required|min:6',
            'type' => 'in:user,doctor,admin' // restrict roles
        ]);

        if ($validator->fails()) {
            return response()->json([
                'message' => 'validation_failed',
                'errors' => $validator->errors()
            ], 422);
        }

        $user = User::create([
            'name' => $request->name,
            'email' => $request->email,
            'type' => $request->input('type', 'user'), // default to user
            'password' => Hash::make($request->password),
        ]);

        // only normal users need details table
        if ($user->type === 'user') {
            UserDetails::create([
                'user_id' => $user->id,
                'status' => 'active',
            ]);
        }

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'user' => $user,
            'token' => $token,
            'role' => $user->type
        ], 201);
    }

    /**
     * Update favorite doctor list
     */
    public function storeFavDoc(Request $request)
    {
        $authUser = Auth::user();
        if (!$authUser) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $saveFav = UserDetails::where('user_id', $authUser->id)->first();

        $docList = json_encode($request->get('favList'));

        if (!$saveFav) {
            $saveFav = UserDetails::create([
                'user_id' => $authUser->id,
                'fav' => $docList,
                'status' => 'active'
            ]);
        } else {
            $saveFav->fav = $docList;
            $saveFav->save();
        }

        return response()->json([
            'success' => 'The Favorite List is updated',
        ], 200);
    }

    /**
     * Logout.
     *
     * @return \Illuminate\Http\Response
     */
    public function logout()
    {
        $user = Auth::user();
        if (!$user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $token = $user->currentAccessToken();
        if ($token) {
            $token->delete();
        }

        return response()->json([
            'success' => 'Logout successfully!',
        ], 200);
    }

    // placeholders
    public function create()
    {
    }
    public function store(Request $request)
    {
    }
    public function show($id)
    {
    }
    public function edit($id)
    {
    }
    public function update(Request $request, $id)
    {
    }
    public function destroy($id)
    {
    }
}
