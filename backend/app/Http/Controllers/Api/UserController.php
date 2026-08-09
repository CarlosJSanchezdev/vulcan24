<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class UserController extends Controller
{
    public function index(): JsonResponse
    {
        $users = User::with('technician')->get()->map(function ($user) {
            return [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'role' => $user->role,
                'technician_id' => $user->technician?->id,
                'created_at' => $user->created_at,
            ];
        });

        return response()->json(['data' => $users]);
    }

    public function updateRole(Request $request, User $user): JsonResponse
    {
        $validated = $request->validate([
            'role' => 'required|in:client,technician,service_center,admin',
        ]);

        $newRole = $validated['role'];
        $currentUser = auth()->user();
        $isSelfUpdate = $currentUser->id === $user->id;
        $isRemovingAdmin = $currentUser->role === 'admin' && $newRole !== 'admin';

        if ($isRemovingAdmin) {
            if ($isSelfUpdate) {
                $adminCount = User::where('role', 'admin')->count();
                if ($adminCount <= 1) {
                    return response()->json([
                        'error' => 'No puedes degradar al último administrador. Crea otro admin primero.',
                    ], 403);
                }
            }
        }

        Log::info('Role change', [
            'changed_by' => $currentUser->id,
            'changed_user' => $user->id,
            'old_role' => $user->role,
            'new_role' => $newRole,
        ]);

        if ($newRole === 'technician' && !$user->technician) {
            $user->technician()->create([
                'availability' => false,
                'rating' => 0,
            ]);
        }

        $user->update(['role' => $newRole]);
        $user->load('technician');

        return response()->json([
            'message' => 'Role updated successfully',
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'role' => $user->role,
                'technician_id' => $user->technician?->id,
                'created_at' => $user->created_at,
            ],
        ]);
    }
}
