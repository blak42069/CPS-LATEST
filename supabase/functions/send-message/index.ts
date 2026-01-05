import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface SendMessageRequest {
  receiver_id: string;
  content: string;
  is_document?: boolean;
  document_url?: string;
  document_name?: string;
  document_size?: number;
  document_type?: string;
  document_expires_at?: string;
}

serve(async (req) => {
  // Handle CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Get auth token from header
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization header" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Initialize Supabase client with user's auth token
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");

    if (!supabaseUrl || !supabaseAnonKey) {
      console.error("Supabase configuration missing");
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: {
        headers: { Authorization: authHeader },
      },
    });

    // Get current user
    const {
      data: { user },
      error: userError,
    } = await supabase.auth.getUser();

    if (userError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get the user's ID from the users table (not the auth_id)
    // The messages table foreign key references users.id, not auth.users.id
    // Try multiple lookup strategies to handle different scenarios:
    // 1. User where auth_id matches (normal case)
    // 2. User where id matches auth_id (for users like Jean Burger where id = auth_id)
    // 3. User where email matches (fallback if auth_id is not set)
    let userRecord = null;
    let userRecordError = null;

    // Strategy 1: Look up by auth_id
    if (user.email) {
      const { data, error } = await supabase
        .from("users")
        .select("id, auth_id")
        .eq("auth_id", user.id)
        .single();
      
      if (!error && data) {
        userRecord = data;
      } else {
        // Strategy 2: Look up by id (in case id = auth_id)
        const { data: data2, error: error2 } = await supabase
          .from("users")
          .select("id, auth_id")
          .eq("id", user.id)
          .single();
        
        if (!error2 && data2) {
          userRecord = data2;
        } else {
          // Strategy 3: Look up by email (fallback)
          const { data: data3, error: error3 } = await supabase
            .from("users")
            .select("id, auth_id")
            .eq("email", user.email)
            .single();
          
          if (!error3 && data3) {
            userRecord = data3;
          } else {
            userRecordError = error3 || error2 || error;
          }
        }
      }
    } else {
      // No email available, try auth_id and id only
      const { data, error } = await supabase
        .from("users")
        .select("id, auth_id")
        .eq("auth_id", user.id)
        .single();
      
      if (!error && data) {
        userRecord = data;
      } else {
        const { data: data2, error: error2 } = await supabase
          .from("users")
          .select("id, auth_id")
          .eq("id", user.id)
          .single();
        
        if (!error2 && data2) {
          userRecord = data2;
        } else {
          userRecordError = error2 || error;
        }
      }
    }

    if (userRecordError || !userRecord) {
      console.error("Error finding user record:", userRecordError);
      console.error("Auth user ID:", user.id);
      console.error("Auth user email:", user.email);
      return new Response(
        JSON.stringify({ 
          error: "User record not found",
          details: `Could not find user record for auth ID: ${user.id}, email: ${user.email || 'N/A'}`
        }),
        {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const senderId = userRecord.id;

    // Parse request body
    const body: SendMessageRequest = await req.json();

    // Validate request
    if (!body.receiver_id) {
      return new Response(
        JSON.stringify({ error: "Missing required field: receiver_id" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const receiverId = body.receiver_id;
    const isDocument = body.is_document === true;
    const content = body.content?.trim() || '';

    // For document messages, content can be empty but document_url is required
    // For regular messages, content is required
    if (isDocument) {
      if (!body.document_url || !body.document_name) {
        return new Response(
          JSON.stringify({ error: "Missing required fields for document: document_url, document_name" }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
    } else {
      if (!content || content.length === 0) {
        return new Response(
          JSON.stringify({ error: "Message content cannot be empty" }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
    }

    if (senderId === receiverId) {
      return new Response(
        JSON.stringify({ error: "Cannot send message to yourself" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Verify receiver exists and is active
    // Also get auth_id for notification creation
    const { data: receiver, error: receiverError } = await supabase
      .from("users")
      .select("id, is_active, auth_id, email")
      .eq("id", receiverId)
      .single();

    if (receiverError || !receiver) {
      return new Response(
        JSON.stringify({ error: "Receiver not found" }),
        {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    if (!receiver.is_active) {
      return new Response(
        JSON.stringify({ error: "Receiver is not active" }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Get receiver's auth_id for notification (user_notifications.user_id references auth.users.id)
    // If auth_id is null, try to find auth.users.id by email
    let receiverAuthId = receiver.auth_id;
    if (!receiverAuthId && receiver.email) {
      // Try to find auth user by email using admin API
      const { data: authUsers, error: authError } = await supabaseService
        .auth.admin.listUsers();
      
      if (!authError && authUsers && authUsers.users) {
        const authUser = authUsers.users.find((u: any) => u.email === receiver.email);
        if (authUser) {
          receiverAuthId = authUser.id;
          console.log(`Found auth user ID for ${receiver.email}: ${receiverAuthId}`);
        }
      }
    }
    
    // Final fallback: use receiver.id if still no auth_id found
    // This might fail if the foreign key constraint is strict, but we'll try
    if (!receiverAuthId) {
      receiverAuthId = receiver.id;
      console.warn(`Warning: Using users.id as fallback for receiver ${receiverId} (auth_id is null)`);
    }

    // Get service role key for inserting message (bypasses RLS)
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    
    if (!supabaseServiceRoleKey) {
      console.error("Service role key missing");
      return new Response(
        JSON.stringify({ error: "Server configuration error: Service role key missing" }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Create service role client for database operations (bypasses RLS)
    const supabaseService = createClient(supabaseUrl, supabaseServiceRoleKey);

    // Prepare message data
    const messageData: any = {
      sender_id: senderId,
      receiver_id: receiverId,
      content: content || (isDocument ? `Document: ${body.document_name}` : ''),
      is_document: isDocument,
    };

    // Add document fields if this is a document message
    if (isDocument) {
      messageData.document_url = body.document_url;
      messageData.document_name = body.document_name;
      messageData.document_size = body.document_size || 0;
      messageData.document_type = body.document_type || 'application/octet-stream';
      messageData.document_expires_at = body.document_expires_at || null;
    }

    // Insert message into database using service role client to bypass RLS
    const { data: message, error: insertError } = await supabaseService
      .from("messages")
      .insert(messageData)
      .select()
      .single();

    if (insertError) {
      console.error("Error inserting message:", insertError);
      return new Response(
        JSON.stringify({ error: "Failed to send message", details: insertError.message }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Broadcast message to both sender and receiver using service role client

    if (!supabaseServiceRoleKey) {
      console.error("Service role key missing");
      // Message was inserted, but broadcast failed - return success anyway
      return new Response(
        JSON.stringify({ 
          success: true, 
          message: message,
          warning: "Message sent but realtime notification may not have been delivered"
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Service role client already created above for message insertion

    // Prepare broadcast payload
    const broadcastPayload: any = {
      id: message.id,
      sender_id: message.sender_id,
      receiver_id: message.receiver_id,
      content: message.content,
      created_at: message.created_at,
      read_at: message.read_at,
      is_document: message.is_document || false,
    };

    // Add document fields if this is a document message
    if (message.is_document) {
      broadcastPayload.document_url = message.document_url;
      broadcastPayload.document_name = message.document_name;
      broadcastPayload.document_size = message.document_size;
      broadcastPayload.document_type = message.document_type;
      broadcastPayload.document_expires_at = message.document_expires_at;
    }

    // Broadcast to sender's channel
    const senderChannel = supabaseService.channel(`private:user:${senderId}`);
    await senderChannel.send({
      type: "broadcast",
      event: "new_message",
      payload: broadcastPayload,
    });

    // Broadcast to receiver's channel
    const receiverChannel = supabaseService.channel(`private:user:${receiverId}`);
    await receiverChannel.send({
      type: "broadcast",
      event: "new_message",
      payload: broadcastPayload,
    });

    // Clean up channels
    await supabaseService.removeChannel(senderChannel);
    await supabaseService.removeChannel(receiverChannel);

    // Create notification for receiver using service role client
    try {
      // Get sender's name for notification using service role client
      const { data: sender } = await supabaseService
        .from("users")
        .select("first_name, last_name")
        .eq("id", senderId)
        .single();

      // Build sender name with proper error handling
      let senderName = "Someone";
      if (sender) {
        const firstName = sender.first_name || "";
        const lastName = sender.last_name || "";
        const fullName = `${firstName} ${lastName}`.trim();
        senderName = fullName || "Someone";
      } else {
        console.warn(`Sender not found for senderId: ${senderId}`);
      }

      console.log(`Creating notification: sender=${senderName}, receiverAuthId=${receiverAuthId}`);

      // Create notification using service role client to bypass RLS
      // Use receiverAuthId (auth.users.id) instead of receiverId (users.id)
      // IMPORTANT: Use template literal (backticks) not regular string for interpolation
      const notificationTitle = `New message from ${senderName}`;
      const { data: notification, error: notifError } = await supabaseService
        .from("user_notifications")
        .insert({
          user_id: receiverAuthId, // Use auth_id for notification (references auth.users.id)
          title: notificationTitle,
          body: isDocument 
            ? `Sent a document: ${body.document_name || 'Document'}`
            : (content.length > 100 ? content.substring(0, 100) + "..." : content),
          category: "chat",
          kind: "CHAT_MESSAGE",
          severity: "info",
          meta: {
            message_id: message.id,
            sender_id: senderId, // Keep users.id in meta for reference
            receiver_users_id: receiverId, // Store users.id in meta for reference
            type: "chat_message",
          },
        })
        .select()
        .single();

      if (notifError) {
        console.error("Error creating notification:", notifError);
      } else {
        console.log("Notification created for receiver:", receiverId);
        
        // Broadcast notification to receiver's notification channel
        // Use receiverAuthId for the channel name (matches what NotificationsRealtimeService subscribes to)
        try {
          const notifChannel = supabaseService.channel(`private:notifications:user:${receiverAuthId}`);
          await notifChannel.send({
            type: "broadcast",
            event: "notification.created",
            payload: {
              notification_id: notification.id,
              recipient_user_id: receiverAuthId, // Use auth_id for channel
              title: notification.title,
              body: notification.body,
              category: notification.category,
              kind: notification.kind,
              severity: notification.severity,
              created_at: notification.created_at,
              meta: notification.meta,
            },
          });
          await supabaseService.removeChannel(notifChannel);
        } catch (broadcastError) {
          console.error("Error broadcasting notification:", broadcastError);
          // Don't fail the request if broadcast fails
        }
      }
    } catch (notifError) {
      // Log but don't fail the request if notification creation fails
      console.error("Error creating notification:", notifError);
    }

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: message 
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error in send-message:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error", details: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});

