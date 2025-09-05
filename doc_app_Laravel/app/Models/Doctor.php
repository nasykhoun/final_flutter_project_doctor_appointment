<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Doctor extends Model
{
    use HasFactory;

    // these are fillable input (added 'image' so you can save the path)
    protected $fillable = [
        'doc_id',
        'category',
        'patients',
        'experience',
        'bio_data',
        'status',
        'image',    // ensure this column exists in your doctors table if you save images here
    ];

    // automatically append computed attributes to model->toArray()/toJson()
    protected $appends = [
        'image_url',
    ];

    /**
     * Relationship: a Doctor belongs to a User
     */
    public function user()
    {
        return $this->belongsTo(User::class);
    }

    /**
     * Accessor: returns a full URL to the doctor's image.
     * It checks:
     * 1) $doctor->image (a path saved in doctors table, e.g. "doctors/abc.jpg")
     * 2) $doctor->user->image (if the image is saved on the user)
     * If none found returns null.
     */
    public function getImageUrlAttribute()
    {
        // Prefer doctor->image, fallback to related user's image if present
        $image = $this->image ?? ($this->user && !empty($this->user->image) ? $this->user->image : null);

        if (!$image) {
            return null;
        }

        // If $image already is a full URL (http:// or https://) return as-is
        if (preg_match('/^https?:\/\//i', $image)) {
            return $image;
        }

        // Otherwise assume it's a storage path like "doctors/abc.jpg"
        return asset('storage/' . ltrim($image, '/'));
    }
}
