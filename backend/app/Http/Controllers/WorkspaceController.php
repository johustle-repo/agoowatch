<?php

namespace App\Http\Controllers;

use App\Services\Workspace;
use Illuminate\Http\Request;

class WorkspaceController extends Controller
{
    public function __construct(private Workspace $workspace) {}

    public function staff(Request $request)
    {
        return view('staff', [
            'roads' => $this->workspace->roadsToCheck(),
            'reports' => $this->workspace->reports($request->user(), 10),
        ]);
    }

    public function admin()
    {
        return view('admin.overview', $this->workspace->overview());
    }

    public function myReports(Request $request)
    {
        return ['data' => $this->workspace->reports($request->user())];
    }

    public function overview()
    {
        return ['data' => $this->workspace->overview()];
    }
}
