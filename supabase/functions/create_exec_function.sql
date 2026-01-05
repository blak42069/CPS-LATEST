-- Function to create the exec function
CREATE OR REPLACE FUNCTION create_exec_function(sql_command text DEFAULT NULL)
RETURNS void AS $$
BEGIN
  -- If no SQL command is provided, use the default exec function definition
  IF sql_command IS NULL THEN
    EXECUTE '
      CREATE OR REPLACE FUNCTION exec(sql text)
      RETURNS void AS $exec_func$
      BEGIN
        EXECUTE sql;
      END;
      $exec_func$ LANGUAGE plpgsql SECURITY DEFINER
      SET search_path = public, extensions;
    ';
  ELSE
    -- Execute the provided SQL command
    EXECUTE sql_command;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, extensions;

-- Function to create any function
CREATE OR REPLACE FUNCTION create_function(function_name text, function_definition text)
RETURNS void AS $$
BEGIN
  -- Execute the function definition
  EXECUTE function_definition;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, extensions;

-- Create the exec function using the create_exec_function
SELECT create_exec_function();

-- Test the exec function
SELECT exec('SELECT 1');
