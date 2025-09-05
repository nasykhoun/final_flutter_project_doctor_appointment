<?php

namespace App\Http\Controllers;

use App\Models\Appointments;
use Illuminate\Http\Request;
use App\Models\User;
use Illuminate\Support\Facades\Auth;

class AppointmentsController extends Controller
{
    /**
     * Display a listing of the resource.
     *
     * @return \Illuminate\Http\Response
     */
    public function index()
    {
        // retrieve all appointments for logged in user
        $appointments = Appointments::where('user_id', Auth::user()->id)
            ->with(['doctorUser.doctor']) // eager load doctor relationship
            ->orderBy('date', 'asc')
            ->get();

        // format the response
        $data = $appointments->map(function ($appt) {
            return [
                'id' => $appt->id,
                'date' => $appt->date,
                'day' => $appt->day,
                'time' => $appt->time,
                'status' => $appt->status,
                'doctor_id' => $appt->doc_id,
                'doctor_name' => $appt->doctorUser->name ?? '',
                'doctor_profile' => $appt->doctorUser->profile_photo_url ?? '',
                'category' => $appt->doctorUser->doctor->category ?? '',
            ];
        });

        return response()->json($data, 200);
    }


    /**
     * Show the form for creating a new resource.
     *
     * @return \Illuminate\Http\Response
     */
    public function create()
    {
        //
    }

    /**
     * Store a newly created resource in storage.
     *
     * @param  \Illuminate\Http\Request  $request
     * @return \Illuminate\Http\Response
     */
    public function store(Request $request)
    {
        //this controller is to store booking details post from mobile app
        $appointment = new Appointments();
        $appointment->user_id = Auth::user()->id;
        $appointment->doc_id = $request->get('doctor_id');
        $appointment->date = $request->get('date');
        $appointment->day = $request->get('day');
        $appointment->time = $request->get('time');
        $appointment->status = 'upcoming'; //new appointment will be saved as 'upcoming' by default
        $appointment->save();

        //if successfully, return status code 200
        return response()->json([
            'success' => 'New Appointment has been made successfully!',
        ], 200);

    }

    /**
     * Display the specified resource.
     *
     * @param  int  $id
     * @return \Illuminate\Http\Response
     */
    public function show($id)
    {
        //
    }

    /**
     * Show the form for editing the specified resource.
     *
     * @param  int  $id
     * @return \Illuminate\Http\Response
     */
    public function edit($id)
    {
        //
    }

    /**
     * Update the specified resource in storage.
     *
     * @param  \Illuminate\Http\Request  $request
     * @param  int  $id
     * @return \Illuminate\Http\Response
     */
    public function update(Request $request, $id)
    {
        //
    }

    /**
     * Remove the specified resource from storage.
     *
     * @param  int  $id
     * @return \Illuminate\Http\Response
     */
    // DELETE /appointments/{id}
    public function destroy(Request $request, $id)
    {
        $user = Auth::user();

        $appt = Appointments::where('id', $id)
            ->when($user->role != 'admin', fn($q) => $q->where('user_id', $user->id))
            ->first();

        if (!$appt) {
            return response()->json(['error' => 'Appointment not found'], 404);
        }

        $appt->delete();

        return response()->json(['success' => 'Appointment deleted'], 200);
    }
    // POST /appointments/{id}/cancel
    public function cancel(Request $request, $id)
    {
        $user = Auth::user();

        $appt = Appointments::where('id', $id)
            ->when($user->role != 'admin', fn($q) => $q->where('user_id', $user->id))
            ->first();

        if (!$appt) {
            return response()->json(['error' => 'Appointment not found'], 404);
        }

        // set status to cancelled (or cancel)
        $appt->status = 'cancel';
        $appt->save();

        return response()->json(['success' => 'Appointment cancelled'], 200);
    }
    // POST /appointments/{id}/complete
    public function complete(Request $request, $id)
    {
        $user = Auth::user();

        $appt = Appointments::where('id', $id)
            ->when($user->role != 'admin', fn($q) => $q->where('user_id', $user->id))
            ->first();

        if (!$appt) {
            return response()->json(['error' => 'Appointment not found'], 404);
        }

        $appt->status = 'complete';
        $appt->save();

        return response()->json(['success' => 'Appointment marked completed'], 200);
    }
}
