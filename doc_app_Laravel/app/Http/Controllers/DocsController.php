<?php

namespace App\Http\Controllers;

use App\Models\Appointments;
use App\Models\Doctor;
use App\Models\Reviews;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class DocsController extends Controller
{
    /**
     * Display a listing of the resource (web dashboard for authenticated doctor).
     */
    public function index()
    {
        $doctor = Auth::user();
        $appointments = Appointments::where('doc_id', $doctor->id)
            ->where('status', 'upcoming')
            ->get();
        $reviews = Reviews::where('doc_id', $doctor->id)
            ->where('status', 'active')
            ->get();

        return view('dashboard')->with([
            'doctor' => $doctor,
            'appointments' => $appointments,
            'reviews' => $reviews,
        ]);
    }

    /**
     * Public API: return list of doctors (JSON).
     * Image is just the filename (to be loaded from Flutter assets).
     */
    public function doctors()
    {
        $doctors = Doctor::with('user')->get()->map(function ($d) {
            return [
                'id' => $d->id,
                'doc_id' => $d->doc_id ?? null,
                'category' => $d->category ?? null,
                'patients' => $d->patients ?? null,
                'experience' => $d->experience ?? null,
                'bio_data' => $d->bio_data ?? null,
                // 👇 only return filename, e.g. "doctor1.jpg"
                'image' => $d->image ?? 'default.jpg',
                'user' => $d->user ? [
                    'id' => $d->user->id,
                    'name' => $d->user->name ?? null,
                    'email' => $d->user->email ?? null,
                ] : null,
            ];
        });

        return response()->json(['doctors' => $doctors], 200);
    }

    /**
     * Public API: show a single doctor.
     * Image is just the filename.
     */
    public function showApi($id)
    {
        $d = Doctor::with('user')->find($id);
        if (!$d) {
            return response()->json(['message' => 'Doctor not found'], 404);
        }

        $payload = [
            'id' => $d->id,
            'doc_id' => $d->doc_id ?? null,
            'category' => $d->category ?? null,
            'patients' => $d->patients ?? null,
            'experience' => $d->experience ?? null,
            'bio_data' => $d->bio_data ?? null,
            // 👇 just filename for Flutter assets
            'image' => $d->image ?? 'default.jpg',
            'user' => $d->user ? [
                'id' => $d->user->id,
                'name' => $d->user->name ?? null,
                'email' => $d->user->email ?? null,
            ] : null,
        ];

        return response()->json(['doctor' => $payload], 200);
    }

    /**
     * Store a newly created review.
     */
    public function store(Request $request)
    {
        $reviews = new Reviews();
        $appointment = Appointments::where('id', $request->get('appointment_id'))->first();

        $reviews->user_id = Auth::user()->id;
        $reviews->doc_id = $request->get('doctor_id');
        $reviews->ratings = $request->get('ratings');
        $reviews->reviews = $request->get('reviews');
        $reviews->reviewed_by = Auth::user()->name;
        $reviews->status = 'active';
        $reviews->save();

        if ($appointment) {
            $appointment->status = 'complete';
            $appointment->save();
        }

        return response()->json([
            'success' => 'The appointment has been completed and reviewed successfully!',
        ], 200);
    }

    // other CRUD methods
    public function create()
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
