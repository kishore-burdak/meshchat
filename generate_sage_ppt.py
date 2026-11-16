from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN
from pptx.enum.shapes import MSO_SHAPE
import os

prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)

# Ultra-modern Professional Dark Theme
BG_COLOR = RGBColor(15, 23, 42)      # Slate 900 (Tailwind) - Very deep professional blue/gray
TITLE_COLOR = RGBColor(56, 189, 248) # Light Blue 400 - Professional tech accent
TEXT_COLOR = RGBColor(241, 245, 249) # Slate 100 - Crisp white/gray
MUTED_COLOR = RGBColor(148, 163, 184) # Slate 400 - For secondary details
ACCENT_LINE = RGBColor(14, 165, 233) # Sky 500

pipeline_img = "/home/jat/.gemini/antigravity/brain/2ea6902d-b11b-439b-b3bf-1067ac42a054/pipeline_diagram_1785927108801.png"
dashboard_img = "/home/jat/.gemini/antigravity/brain/2ea6902d-b11b-439b-b3bf-1067ac42a054/performance_dashboard_1785927120031.png"

def apply_base_theme(slide):
    # Solid background
    background = slide.background
    fill = background.fill
    fill.solid()
    fill.fore_color.rgb = BG_COLOR
    
    # Modern top accent bar
    top_bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(0), Inches(0), Inches(13.333), Inches(0.08))
    top_bar.fill.solid()
    top_bar.fill.fore_color.rgb = ACCENT_LINE
    top_bar.line.fill.background()

def add_title_slide(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    apply_base_theme(slide)
    
    # Add a decorative square accent
    sq = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(1), Inches(1.5), Inches(0.4), Inches(0.4))
    sq.fill.solid()
    sq.fill.fore_color.rgb = TITLE_COLOR
    sq.line.fill.background()
    
    # Title
    title_box = slide.shapes.add_textbox(Inches(1), Inches(2.1), Inches(11), Inches(1.5))
    tf = title_box.text_frame
    tf.word_wrap = True
    p = tf.add_paragraph()
    p.text = "SAGE AutoML Algorithm"
    p.font.name = 'Segoe UI'
    p.font.size = Pt(58)
    p.font.bold = True
    p.font.color.rgb = TITLE_COLOR
    
    # Subtitle
    sub_box = slide.shapes.add_textbox(Inches(1), Inches(3.4), Inches(11), Inches(1))
    tf_sub = sub_box.text_frame
    p_sub = tf_sub.add_paragraph()
    p_sub.text = "Sequential Analysis & Genealogic Evolution"
    p_sub.font.name = 'Segoe UI'
    p_sub.font.size = Pt(32)
    p_sub.font.color.rgb = TEXT_COLOR
    
    # Details (Bottom aligned)
    det_box = slide.shapes.add_textbox(Inches(1), Inches(5.2), Inches(11), Inches(1.5))
    tf_det = det_box.text_frame
    
    details = [
        "Student: Kishore | B.Tech Artificial Intelligence & Data Science",
        "Engineering College Bikaner",
        "Defence Research and Development Organisation (DRDO), Defence Laboratory Jodhpur",
        "11 May 2026 – 11 July 2026"
    ]
    for d in details:
        p_det = tf_det.add_paragraph()
        p_det.text = d
        p_det.font.name = 'Segoe UI'
        p_det.font.size = Pt(20)
        p_det.font.color.rgb = MUTED_COLOR
        p_det.space_after = Pt(8)

def add_content_slide(prs, title, bullets):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    apply_base_theme(slide)
    
    # Slide Title
    title_box = slide.shapes.add_textbox(Inches(1), Inches(0.7), Inches(11.3), Inches(0.8))
    tf = title_box.text_frame
    p = tf.add_paragraph()
    p.text = title
    p.font.name = 'Segoe UI'
    p.font.size = Pt(38)
    p.font.bold = True
    p.font.color.rgb = TITLE_COLOR
    
    # Content
    content_box = slide.shapes.add_textbox(Inches(1), Inches(1.8), Inches(11.3), Inches(5.2))
    tf_c = content_box.text_frame
    tf_c.word_wrap = True
    
    for i, b in enumerate(bullets):
        if i == 0:
            p_b = tf_c.paragraphs[0]
        else:
            p_b = tf_c.add_paragraph()
            
        p_b.font.name = 'Segoe UI'
        if b.startswith("###"): # Subheader
            p_b.text = b.replace("###", "").strip()
            p_b.font.size = Pt(26)
            p_b.font.color.rgb = TITLE_COLOR
            p_b.font.bold = True
            p_b.space_before = Pt(20)
            p_b.space_after = Pt(8)
        else:
            p_b.text = "•  " + b if not b.startswith("•") and not b.startswith("↓") and b.strip() != "" else b
            if b.startswith("↓"):
                p_b.text = b
                p_b.font.color.rgb = TITLE_COLOR
                p_b.alignment = PP_ALIGN.CENTER
            else:
                p_b.font.color.rgb = TEXT_COLOR
            
            p_b.font.size = Pt(22)
            p_b.space_before = Pt(6)
            p_b.space_after = Pt(6)
            
            # Indent if bullet
            if p_b.text.startswith("•"):
                p_b.level = 0
                
def add_image_slide(prs, title, img_path):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    apply_base_theme(slide)
    
    title_box = slide.shapes.add_textbox(Inches(1), Inches(0.7), Inches(11.3), Inches(0.8))
    tf = title_box.text_frame
    p = tf.add_paragraph()
    p.text = title
    p.font.name = 'Segoe UI'
    p.font.size = Pt(38)
    p.font.bold = True
    p.font.color.rgb = TITLE_COLOR
    
    if os.path.exists(img_path):
        # Adding a subtle border/frame around the image
        frame = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(2.45), Inches(1.75), Inches(8.4), Inches(5.4))
        frame.fill.solid()
        frame.fill.fore_color.rgb = RGBColor(30, 41, 59) # slightly lighter than bg
        frame.line.color.rgb = TITLE_COLOR
        
        slide.shapes.add_picture(img_path, Inches(2.5), Inches(1.8), Inches(8.3), Inches(5.3))

# --- BUILD SLIDES ---
add_title_slide(prs)

add_content_slide(prs, "Organization Overview", [
    "### DRDO & Defence Laboratory Jodhpur",
    "India's premier defence research organization.",
    "Develops advanced, state-of-the-art defence technologies for national security.",
    "Conducts cutting-edge research in AI, Machine Learning, Electronics, and Sensors.",
    "### Internship Objectives",
    "Gain practical industry experience in deploying scalable AI solutions.",
    "Develop robust, reliable, and secure Machine Learning architectures."
])

add_content_slide(prs, "The Problem Statement", [
    "### Limitations of Existing AutoML Systems",
    "Data Leakage during the preprocessing and scaling phases.",
    "Optimistic Bias leading to highly unreliable model evaluation metrics.",
    "Poor Generalization when exposed to unseen, real-world data distributions.",
    "Lack of Uncertainty Estimation in final predictions.",
    "### The Solution Paradigm",
    "Traditional AutoML pipelines are fundamentally plagued by these structural problems.",
    "SAGE AutoML is engineered from the ground up to provide rigorous, research-grade solutions."
])

add_content_slide(prs, "Objectives of SAGE AutoML", [
    "### Core Engineering Goals",
    "Implement True Nested Cross Validation for unbiased evaluation.",
    "Utilize Bayesian Hyperparameter Optimization for efficient tuning.",
    "Support a diverse array of Ten Advanced Machine Learning Algorithms.",
    "Integrate Conformal Prediction for robust Uncertainty Quantification.",
    "Enforce Automated Leakage Detection Mechanisms throughout the pipeline.",
    "Provide MLflow Integration for comprehensive experiment tracking.",
    "Leverage Local Mistral LLM for automated, human-readable AI insights."
])

add_content_slide(prs, "System Architecture - Logical Flow", [
    "### Complete AutoML Pipeline",
    "CSV Dataset → Data Loading → Data Cleaning → EDA",
    "↓",
    "Leakage Detection → Task Identification → Feature Selection",
    "↓",
    "Nested Cross Validation → Optuna Optimization",
    "↓",
    "10 Machine Learning Models → Stacking Ensemble",
    "↓",
    "Conformal Prediction → LLM Analysis (Mistral) → Final Report"
])

add_image_slide(prs, "System Architecture - Visual Model", pipeline_img)

add_content_slide(prs, "Technologies and Algorithms Used", [
    "### Modern Tech Stack",
    "Programming Language: Python 3.x",
    "Core Libraries: Scikit-learn, Pandas, NumPy, Optuna, MLflow, SHAP, Rich, Ollama",
    "### Supervised Machine Learning Models",
    "Gradient Boosting: LightGBM, XGBoost, CatBoost, HistGradientBoosting",
    "Ensembles: Random Forest, Extra Trees, AdaBoost",
    "Linear Models: Logistic Regression, Ridge Regression",
    "Distance & Network Models: K-Nearest Neighbors (KNN), Multi-Layer Perceptron (MLP)"
])

add_content_slide(prs, "Core Features of SAGE AutoML", [
    "### Key Technical Innovations",
    "Automatic Data Cleaning & Exploratory Data Analysis (EDA).",
    "Robust Data Leakage Detection algorithms.",
    "Nested Cross Validation architecture.",
    "Bayesian Optimization via Optuna for Hyperparameter Tuning.",
    "Dynamic Stacking Ensemble generation for maximal accuracy.",
    "Conformal Prediction and Expected Model Calibration metrics.",
    "SHAP (SHapley Additive exPlanations) for model transparency."
])

add_content_slide(prs, "Results and Performance Metrics", [
    "### Quantifiable Outcomes",
    "Achieved significantly better generalization performance across isolated test sets.",
    "Validated absolute zero preprocessing leakage throughout the pipeline execution.",
    "Delivered mathematically reliable model evaluation via Nested Cross Validation.",
    "Successfully achieved 95% conformal prediction coverage bounds.",
    "Maintained consistently low Expected Calibration Error (ECE).",
    "Ensured 100% experiment reproducibility via MLflow server.",
    "Generated human-readable AI insights automatically using local Mistral LLM."
])

add_image_slide(prs, "Performance Dashboard Analysis", dashboard_img)

add_content_slide(prs, "Challenges Faced & Solutions", [
    "### Overcoming Engineering Obstacles",
    "Preventing Data Leakage: Solved via strict pipeline state isolation.",
    "Optimization Complexity: Solved utilizing Optuna's intelligent Bayesian pruning.",
    "Computational Bottlenecks: Solved through optimized parallel processing (Joblib).",
    "Algorithm Selection: Solved via automated task identification logic.",
    "Model Calibration: Solved by applying conformal prediction for confidence bounds.",
    "Experiment Reproducibility: Solved entirely by integrating MLflow tracking servers.",
    "LLM Privacy: Solved using the Ollama framework to run Mistral purely locally."
])

add_content_slide(prs, "Learning Outcomes", [
    "### Professional Skills Gained",
    "Machine Learning & AutoML System Development.",
    "Advanced Python Programming & Software Architecture Design.",
    "Implementation of Nested Cross Validation & Bayesian Optimization.",
    "Application of Conformal Prediction & SHAP Explainability.",
    "MLOps implementation and tracking utilizing MLflow.",
    "Local Large Language Models (LLM) Integration.",
    "Academic Research Methodology & Complex Problem Solving."
])

add_content_slide(prs, "Conclusion", [
    "### Project Summary",
    "Successfully designed and developed a research-grade AutoML pipeline.",
    "Effectively eliminated evaluation bias and preprocessing data leakage.",
    "Drastically improved the reliability of automated model selection.",
    "Integrated robust uncertainty estimation and explainable AI (SHAP) for transparency.",
    "Mastered modern AI system design and software engineering principles suitable for defence applications."
])

add_content_slide(prs, "Questions & Answers", [
    "### Thank You",
    "SAGE AutoML - Sequential Analysis & Genealogic Evolution",
    "",
    "Defence Research and Development Organisation (DRDO)",
    "Defence Laboratory Jodhpur"
])

prs.save('/home/jat/Desktop/meshchat/FINAL_SAGE.pptx')
print("Successfully saved minimalist professional presentation to FINAL_SAGE.pptx")
