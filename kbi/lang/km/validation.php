<?php

// Khmer validation messages for the rules KBI uses. Missing keys fall back to English.
return [
    'required' => 'សូមបំពេញ :attribute។',
    'required_if' => 'សូមបំពេញ :attribute។',
    'required_without' => 'សូមបំពេញ :attribute។',
    'email' => ':attribute ត្រូវតែជាអ៊ីមែលត្រឹមត្រូវ។',
    'unique' => ':attribute នេះត្រូវបានប្រើរួចហើយ។',
    'confirmed' => 'ការបញ្ជាក់ :attribute មិនត្រូវគ្នា។',
    'integer' => ':attribute ត្រូវតែជាលេខគត់។',
    'numeric' => ':attribute ត្រូវតែជាលេខ។',
    'date' => ':attribute មិនមែនជាកាលបរិច្ឆេទត្រឹមត្រូវទេ។',
    'before_or_equal' => ':attribute មិនអាចលើសពីថ្ងៃនេះទេ។',
    'in' => ':attribute ដែលបានជ្រើសមិនត្រឹមត្រូវ។',
    'exists' => ':attribute ដែលបានជ្រើសមិនត្រឹមត្រូវ។',
    'regex' => 'ទម្រង់ :attribute មិនត្រឹមត្រូវ។',
    'image' => ':attribute ត្រូវតែជារូបភាព។',
    'mimes' => ':attribute ត្រូវតែជាឯកសារប្រភេទ៖ :values។',
    'file' => ':attribute ត្រូវតែជាឯកសារ។',
    'max' => [
        'numeric' => ':attribute មិនអាចលើសពី :max ទេ។',
        'file' => ':attribute មិនអាចធំជាង :max KB ទេ។',
        'string' => ':attribute មិនអាចលើសពី :max តួអក្សរទេ។',
        'array' => ':attribute មិនអាចមានលើសពី :max ធាតុទេ។',
    ],
    'min' => [
        'numeric' => ':attribute ត្រូវតែយ៉ាងតិច :min។',
        'file' => ':attribute ត្រូវតែយ៉ាងតិច :min KB។',
        'string' => ':attribute ត្រូវតែមានយ៉ាងតិច :min តួអក្សរ។',
        'array' => ':attribute ត្រូវតែមានយ៉ាងតិច :min ធាតុ។',
    ],
    'password' => [
        'letters' => ':attribute ត្រូវតែមានអក្សរយ៉ាងតិចមួយ។',
        'numbers' => ':attribute ត្រូវតែមានលេខយ៉ាងតិចមួយ។',
        'uncompromised' => ':attribute នេះបានលេចធ្លាយក្នុងទិន្នន័យ។ សូមជ្រើសពាក្យសម្ងាត់ផ្សេង។',
    ],
    'attributes' => [
        'email' => 'អ៊ីមែល', 'password' => 'ពាក្យសម្ងាត់', 'name' => 'ឈ្មោះ', 'phone' => 'ទូរស័ព្ទ',
        'business_name' => 'ឈ្មោះអាជីវកម្ម', 'name_en' => 'ឈ្មោះ (អង់គ្លេស)', 'amount' => 'ចំនួនទឹកប្រាក់', 'message' => 'សារ',
    ],
];
