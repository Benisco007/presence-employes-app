<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\LeaveRequestStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\LeaveRequest\AttachmentRequest;
use App\Http\Requests\LeaveRequest\RejectLeaveRequest;
use App\Http\Requests\LeaveRequest\StoreLeaveRequest;
use App\Http\Resources\LeaveRequestResource;
use App\Models\LeaveRequest;
use App\Notifications\LeaveRequestDecisionNotification;
use App\Services\LeaveRequestService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;

class LeaveRequestController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $leaveRequests = LeaveRequest::query()
            ->where('user_id', $request->user()->id)
            ->when($request->filled('status'), fn ($query) => $query->where('status', $request->string('status')->toString()))
            ->latest()
            ->paginate((int) $request->integer('per_page', 15));

        return LeaveRequestResource::collection($leaveRequests);
    }

    public function store(StoreLeaveRequest $request, LeaveRequestService $service): JsonResponse
    {
        $validated = $request->validated();

        if ($service->hasOverlap($request->user()->id, $validated['start_date'], $validated['end_date'])) {
            return response()->json([
                'message' => 'Cette demande chevauche une demande existante.',
            ], 409);
        }

        $leaveRequest = LeaveRequest::create([
            ...$validated,
            'user_id' => $request->user()->id,
            'status' => LeaveRequestStatus::Pending,
        ]);

        return response()->json([
            'data' => new LeaveRequestResource($leaveRequest),
        ], 201);
    }

    public function attachment(AttachmentRequest $request, LeaveRequest $leaveRequest): JsonResponse
    {
        Gate::authorize('viewOwn', $leaveRequest);

        $path = $request->file('file')->store('leave-requests', 'public');
        $leaveRequest->update(['attachment_path' => $path]);

        return response()->json([
            'data' => new LeaveRequestResource($leaveRequest->refresh()),
        ]);
    }

    public function team(Request $request): AnonymousResourceCollection
    {
        Gate::authorize('viewAny', LeaveRequest::class);

        $leaveRequests = LeaveRequest::query()
            ->with('user')
            ->where('user_id', '!=', $request->user()->id)
            ->when(! $request->user()->isDirector(), fn ($query) => $query->whereHas(
                'user',
                fn ($userQuery) => $userQuery->where('department_id', $request->user()->department_id)
            ))
            ->when($request->filled('status'), fn ($query) => $query->where('status', $request->string('status')->toString()))
            ->latest()
            ->paginate((int) $request->integer('per_page', 15));

        return LeaveRequestResource::collection($leaveRequests);
    }

    public function approve(Request $request, LeaveRequest $leaveRequest): JsonResponse
    {
        $this->authorizeLeaveReview($request, $leaveRequest);

        if ($leaveRequest->status !== LeaveRequestStatus::Pending) {
            return response()->json(['message' => 'Cette demande a déjà été traitée.'], 422);
        }

        $leaveRequest->update([
            'status' => LeaveRequestStatus::Approved,
            'reviewed_by' => $request->user()->id,
            'reviewed_at' => now(),
            'rejection_comment' => null,
        ]);
        $leaveRequest->user->notify(new LeaveRequestDecisionNotification('approved', $leaveRequest->id));

        return response()->json(['data' => new LeaveRequestResource($leaveRequest->refresh())]);
    }

    public function reject(RejectLeaveRequest $request, LeaveRequest $leaveRequest): JsonResponse
    {
        $this->authorizeLeaveReview($request, $leaveRequest);

        if ($leaveRequest->status !== LeaveRequestStatus::Pending) {
            return response()->json(['message' => 'Cette demande a déjà été traitée.'], 422);
        }

        $comment = $request->validated('comment');
        $leaveRequest->update([
            'status' => LeaveRequestStatus::Rejected,
            'rejection_comment' => $comment,
            'reviewed_by' => $request->user()->id,
            'reviewed_at' => now(),
        ]);
        $leaveRequest->user->notify(new LeaveRequestDecisionNotification('rejected', $leaveRequest->id, $comment));

        return response()->json(['data' => new LeaveRequestResource($leaveRequest->refresh())]);
    }

    private function authorizeLeaveReview(Request $request, LeaveRequest $leaveRequest): void
    {
        Gate::authorize('review', $leaveRequest);
    }
}
