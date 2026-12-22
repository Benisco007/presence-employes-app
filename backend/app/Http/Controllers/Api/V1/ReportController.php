<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\AttendanceStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Report\ReportExportRequest;
use App\Http\Requests\Report\ReportRequest;
use App\Services\ReportService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;

class ReportController extends Controller
{
    private const PER_PAGE = 50;

    /**
     * Rapport de présence filtré, paginé (Responsable / RH et Directeur).
     */
    public function index(ReportRequest $request, ReportService $reports): JsonResponse
    {
        $page = $reports->query($request->validated())->paginate(self::PER_PAGE);

        return response()->json([
            'data' => $page->getCollection()->map(fn ($row) => $reports->row($row))->values(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    /**
     * Export du rapport. CSV disponible ; le PDF nécessite un paquet à ajouter
     * au projet (composer.json est à Béni).
     */
    public function export(ReportExportRequest $request, ReportService $reports): JsonResponse|StreamedResponse
    {
        if ($request->validated('format') === 'pdf') {
            $message = 'L\'export PDF n\'est pas encore disponible. Utilisez le format csv.';

            return response()->json([
                'message' => $message,
                'errors' => ['format' => [$message]],
            ], 422);
        }

        $filters = $request->safe()->except('format');
        $filename = 'rapport-presences-'.now()->format('Ymd-His').'.csv';

        return response()->streamDownload(function () use ($reports, $filters): void {
            $out = fopen('php://output', 'w');

            // BOM UTF-8 : Excel affiche correctement les accents.
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, ['Date', 'Matricule', 'Nom', 'Service', 'Statut', 'Heure de pointage'], ';', '"', '\\');

            foreach ($reports->query($filters)->cursor() as $row) {
                fputcsv($out, [
                    Carbon::parse($row->attendance_date)->format('Y-m-d'),
                    $row->matricule,
                    $row->employee_name,
                    $row->department_name,
                    AttendanceStatus::tryFrom($row->status)?->label() ?? $row->status,
                    $row->captured_at ? Carbon::parse($row->captured_at)->format('H:i') : '',
                ], ';', '"', '\\');
            }

            fclose($out);
        }, $filename, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }
}
