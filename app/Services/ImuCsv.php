<?php

namespace App\Services;

class ImuCsv
{
    public const LABELS = [
        'unchecked' => 'Belum diperiksa',
        'valid' => 'Valid',
        'empty' => 'Kosong',
        'invalid' => 'Bermasalah',
    ];

    public function inspect(string $path): array
    {
        $file = is_file($path) && is_readable($path) ? fopen($path, 'rb') : false;
        if ($file === false) {
            return ['unchecked', 'Cannot read IMU CSV'];
        }

        try {
            $header = trim((string) fgets($file, 1024));
            if ($header !== 'timestamp,sensor,x,y,z') {
                return [$header === '' && feof($file) ? 'empty' : 'invalid', 'Invalid IMU CSV header.'];
            }

            $last = ['ACCEL' => 0, 'GYRO' => 0];
            $hasRows = false;
            while (($line = fgets($file, 1024)) !== false) {
                $hasRows = true;
                $row = explode(',', trim($line));
                if (count($row) !== 5 || ! isset($last[$row[1]]) || ! ctype_digit($row[0])
                    || (int) $row[0] <= $last[$row[1]]) {
                    return ['invalid', 'Invalid sensor or timestamp in IMU CSV.'];
                }

                foreach (array_slice($row, 2) as $axis) {
                    if (! is_numeric($axis) || ! is_finite((float) $axis)) {
                        return ['invalid', 'Invalid IMU axis.'];
                    }
                }
                $last[$row[1]] = (int) $row[0];
            }

            if (! feof($file) || min($last) <= 0) {
                return [$hasRows ? 'invalid' : 'empty', 'IMU requires ACCEL and GYRO samples.'];
            }

            return ['valid', null];
        } finally {
            fclose($file);
        }
    }
}
