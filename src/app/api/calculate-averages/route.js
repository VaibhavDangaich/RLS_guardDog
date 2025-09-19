import { NextResponse } from 'next/server'
import { getCurrentUser } from '@/lib/auth'

export async function POST(request) {
  try {
    // Check if user is authenticated and has permission
    const { user, profile, error } = await getCurrentUser()
    
    if (error || !user) {
      return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    // Only head teachers can trigger this function
    if (profile.role !== 'head_teacher') {
      return NextResponse.json({ error: 'Insufficient permissions' }, { status: 403 })
    }

    // Call the Supabase Edge Function
    const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL
    const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY
    
    if (!supabaseUrl || !serviceRoleKey) {
      return NextResponse.json(
        { error: 'Server configuration error', message: 'Missing environment variables' },
        { status: 500 }
      )
    }
    
    const response = await fetch(`${supabaseUrl}/functions/v1/calculate-class-averages`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${serviceRoleKey}`,
        'Content-Type': 'application/json',
      },
    })

    if (!response.ok) {
      throw new Error(`Edge function failed: ${response.statusText}`)
    }

    const result = await response.json()

    return NextResponse.json({
      success: true,
      data: result
    })

  } catch (error) {
    console.error('Error calling calculate averages function:', error)
    return NextResponse.json(
      { error: 'Failed to calculate averages', message: error.message },
      { status: 500 }
    )
  }
}

export async function GET() {
  return NextResponse.json({ error: 'Method not allowed' }, { status: 405 })
}
