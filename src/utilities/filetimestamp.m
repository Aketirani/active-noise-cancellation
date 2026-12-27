function text = filetimestamp(info, time_zone)
% Format a file's modification time in the configured time zone.
% The serial date returned by dir is expressed in the system's local time.
timestamp = datetime(info.datenum, 'ConvertFrom', 'datenum', ...
    'TimeZone', 'local', 'Format', 'dd-MMM-yyyy HH:mm:ss');
timestamp.TimeZone = time_zone;
text = char(timestamp);
end
